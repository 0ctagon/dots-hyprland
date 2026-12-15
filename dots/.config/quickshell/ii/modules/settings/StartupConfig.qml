import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets

// What starts at login: Hyprland startup commands (hyprland/execs.lua,
// custom/execs.lua) and enabled systemd user services. All edits go through
// scripts/hyprland/startup_manager.py and take effect at next login.
ContentPage {
    id: page
    forceWidth: true

    readonly property string scriptPath: Quickshell.shellPath("scripts/hyprland/startup_manager.py")
    readonly property string statePath: FileUtils.trimFileProtocol(`${Directories.state}/user/startup_disabled_units.json`)
    property var execs: []
    property var units: []
    // Hyprland entries grouped by the comment above them in execs.lua, yours last
    readonly property var execGroups: {
        let groups = [];
        for (const e of page.execs) {
            const name = e.file === "custom" ? Translation.tr("Added by you") : (e.group || Translation.tr("Other"));
            let g = groups.find(g => g.name === name);
            if (!g) {
                g = { name: name, items: [] };
                groups.push(g);
            }
            g.items.push(e);
        }
        return groups;
    }
    property string error: ""

    Component.onCompleted: refresh()

    // Process ignores running = true while already running: queue so quick toggles aren't lost
    property var queue: []

    function refresh() {
        if (listProc.running)
            listProc.stale = true;
        else
            listProc.running = true;
    }

    function run(args) {
        page.error = "";
        page.queue.push(["python3", page.scriptPath].concat(args));
        page.next();
    }

    function next() {
        if (actionProc.running)
            return;
        if (page.queue.length === 0) {
            page.refresh();
            return;
        }
        actionProc.command = page.queue.shift();
        actionProc.running = true;
    }

    Process {
        id: listProc
        command: ["python3", page.scriptPath, "list", "--state", page.statePath]
        property bool stale: false // a change landed while listing: list again
        onExited: if (stale) {
            stale = false;
            running = true;
        }
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    page.execs = data.execs;
                    page.units = data.units;
                } catch (e) {
                    page.error = Translation.tr("Couldn't read startup entries: %1").arg(e);
                }
            }
        }
    }

    Process {
        id: actionProc
        stderr: StdioCollector {
            onStreamFinished: if (text.trim().length > 0) page.error = text.trim()
        }
        onExited: page.next()
    }

    // One startup entry: title, subtitle, optional delete button, switch
    component StartupRow: Rectangle {
        id: row
        property string title
        property string subtitle
        property string warning
        property bool checked
        property bool switchable: true
        property bool removable: false
        property bool monospace: false
        // When set, turning off first asks for confirmation with this text
        property string confirmText: ""
        property bool confirming: false
        signal toggled(bool on)
        signal removeClicked

        // Each entry is its own card so rows don't run together
        Layout.fillWidth: true
        implicitHeight: rowContent.implicitHeight + 2 * 12
        radius: Appearance.rounding.small
        color: Appearance.colors.colLayer2

        RowLayout {
            id: rowContent
            anchors {
                fill: parent
                leftMargin: 16
                rightMargin: 12
                topMargin: 12
                bottomMargin: 12
            }
            spacing: 10
            opacity: row.checked ? 1 : 0.6

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                StyledText {
                    Layout.fillWidth: true
                    text: row.title
                    elide: Text.ElideRight
                    font.family: row.monospace ? Appearance.font.family.monospace : Appearance.font.family.main
                    font.pixelSize: row.monospace ? Appearance.font.pixelSize.smaller : Appearance.font.pixelSize.small
                    color: Appearance.colors.colOnSecondaryContainer
                    StyledToolTip {
                        extraVisibleCondition: false
                        alternativeVisibleCondition: titleHover.containsMouse && parent.truncated
                        text: row.title
                    }
                    MouseArea {
                        id: titleHover
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.NoButton
                    }
                }
                StyledText {
                    Layout.fillWidth: true
                    visible: text.length > 0
                    text: row.subtitle
                    elide: Text.ElideRight
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    color: Appearance.colors.colSubtext
                }
                RowLayout { // Confirmation before turning off something important
                    Layout.fillWidth: true
                    Layout.topMargin: 4
                    visible: row.confirming
                    spacing: 6
                    MaterialSymbol {
                        text: "warning"
                        iconSize: Appearance.font.pixelSize.larger
                        color: Appearance.colors.colError
                    }
                    StyledText {
                        Layout.fillWidth: true
                        text: Translation.tr("Turn off? %1").arg(row.confirmText)
                        wrapMode: Text.Wrap
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colError
                    }
                    DialogButton {
                        buttonText: Translation.tr("Cancel")
                        onClicked: row.confirming = false
                    }
                    DialogButton {
                        buttonText: Translation.tr("Turn off")
                        onClicked: {
                            row.confirming = false;
                            row.toggled(false);
                        }
                    }
                }
                StyledText {
                    Layout.fillWidth: true
                    visible: text.length > 0
                    text: row.warning
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    font.italic: true
                    color: Appearance.colors.colSubtext
                }
            }
            RippleButton {
                visible: row.removable
                implicitWidth: 32
                implicitHeight: 32
                buttonRadius: Appearance.rounding.full
                onClicked: row.removeClicked()
                contentItem: MaterialSymbol {
                    anchors.centerIn: parent
                    horizontalAlignment: Text.AlignHCenter
                    text: "delete"
                    iconSize: Appearance.font.pixelSize.larger
                    color: Appearance.colors.colOnSecondaryContainer
                }
                StyledToolTip {
                    text: Translation.tr("Remove")
                }
            }
            StyledSwitch {
                id: rowSwitch
                Layout.alignment: Qt.AlignVCenter
                enabled: row.switchable && !row.confirming
                opacity: row.switchable ? 1 : 0.4
                checked: row.checked
                onClicked: {
                    if (!checked && row.confirmText.length > 0) {
                        rowSwitch.checked = Qt.binding(() => row.checked); // stay on until confirmed
                        row.confirming = true;
                        return;
                    }
                    row.toggled(checked);
                }
            }
        }
    }

    NoticeBox {
        Layout.fillWidth: true
        materialIcon: "info"
        text: Translation.tr("Changes apply at next login. Nothing is stopped or started right now.")
    }

    NoticeBox {
        Layout.fillWidth: true
        visible: page.error.length > 0
        materialIcon: "error"
        color: Appearance.colors.colErrorContainer ?? Appearance.colors.colLayer2
        text: page.error
    }

    ContentSection {
        icon: "rocket_launch"
        title: Translation.tr("Started by Hyprland")

        Repeater {
            model: page.execGroups
            delegate: ContentSubsection {
                id: group
                required property var modelData
                title: group.modelData.name
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Repeater {
                        model: group.modelData.items
                        delegate: StartupRow {
                            required property var modelData
                            title: modelData.command
                            monospace: true
                            subtitle: [modelData.workspace > 0 ? Translation.tr("workspace %1").arg(modelData.workspace) : "",
                                modelData.note].filter(s => s && s.length > 0).join(" · ")
                            warning: modelData.essential ? Translation.tr("Required by the desktop") : ""
                            checked: modelData.enabled
                            switchable: !modelData.essential
                            removable: modelData.file === "custom"
                            confirmText: modelData.confirm ?? ""
                            onToggled: on => page.run(["toggle-exec", "--file", modelData.file, "--line", String(modelData.line), "--expect", modelData.command, on ? "--enable" : "--disable"])
                            onRemoveClicked: page.run(["remove-exec", "--line", String(modelData.line), "--expect", modelData.command])
                        }
                    }
                }
            }
        }

        ContentSubsection {
            title: Translation.tr("Add an app")
            tooltip: Translation.tr("Saved in ~/.config/hypr/custom/execs.lua")

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                MaterialTextField {
                    id: newCommand
                    Layout.fillWidth: true
                    placeholderText: Translation.tr("Command, e.g. discord")
                    onAccepted: addButton.clicked()
                }
                ConfigSpinBox {
                    id: newWorkspace
                    Layout.fillWidth: false
                    icon: "workspaces"
                    text: Translation.tr("Workspace (0 = any)")
                    from: 0
                    to: 10
                    stepSize: 1
                    value: 0
                }
                RippleButtonWithIcon {
                    id: addButton
                    materialIcon: "add"
                    mainText: Translation.tr("Add")
                    enabled: newCommand.text.trim().length > 0
                    onClicked: {
                        if (newCommand.text.trim().length === 0)
                            return;
                        page.run(["add-exec", "--command", newCommand.text.trim(), "--workspace", String(newWorkspace.value)]);
                        newCommand.text = "";
                    }
                }
            }
        }
    }

    ContentSection {
        icon: "settings_applications"
        title: Translation.tr("Background services")

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: page.units
                delegate: StartupRow {
                    required property var modelData
                    title: modelData.description || modelData.unit
                    subtitle: [modelData.unit, modelData.note].filter(s => s && s.length > 0).join(" · ")
                    checked: modelData.enabled
                    confirmText: modelData.confirm ?? ""
                    onToggled: on => page.run(["toggle-unit", "--unit", modelData.unit, "--state", page.statePath, on ? "--enable" : "--disable"])
                }
            }
        }
    }
}
