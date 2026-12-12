pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Io
import qs.services
import qs.modules.common
import qs.modules.common.widgets

/**
 * Always-visible notepad for the right sidebar with a fixed number of numbered pages.
 * Persisted as JSON ({ current, notes: [{ content }] }) to Directories.sidebarNotesJsonPath.
 * The older single-note text file (Directories.sidebarNotesPath) is migrated as page 1.
 */
Rectangle {
    id: root
    radius: Appearance.rounding.normal
    color: Appearance.colors.colLayer1
    clip: true

    readonly property int pageCount: 5
    property var pages: Array(pageCount).fill("")
    property int currentIndex: 0
    property bool loaded: false
    property bool dirty: false
    property bool switching: false // Ignore text changes caused by switching pages
    property bool migrateLegacy: false
    property string errorText: "" // Shown in the header; empty when all is well

    // Writes the editor text back into pages (reassigned so bindings update)
    function storeCurrent() {
        const pages = root.pages.slice(0);
        pages[root.currentIndex] = textArea.text;
        root.pages = pages;
    }

    function selectPage(index) {
        if (index < 0 || index >= root.pageCount || index === root.currentIndex)
            return;
        storeCurrent();
        root.currentIndex = index;
        showPage();
        markDirty();
    }

    function showPage() {
        root.switching = true;
        textArea.text = root.pages[root.currentIndex] ?? "";
        textArea.cursorPosition = textArea.text.length;
        root.switching = false;
    }

    function markDirty() {
        if (!root.loaded)
            return;
        root.dirty = true;
        saveDebounce.restart();
    }

    function save() {
        if (!root.loaded || !root.dirty)
            return;
        saveDebounce.stop();
        storeCurrent();
        noteFile.setText(JSON.stringify({
            "current": root.currentIndex,
            "notes": root.pages.map(content => ({ "content": content }))
        }, null, 2));
        root.dirty = false;
    }

    function applyLoaded(contents, current) {
        const pages = Array(root.pageCount).fill("");
        contents.slice(0, root.pageCount).forEach((content, i) => pages[i] = content);
        root.pages = pages;
        root.currentIndex = Math.max(0, Math.min(current ?? 0, root.pageCount - 1));
        showPage();
        root.loaded = true;
    }

    Component.onDestruction: save()

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        Item {
            id: header
            Layout.fillWidth: true
            Layout.leftMargin: 14
            Layout.rightMargin: 14
            Layout.topMargin: 10
            implicitHeight: pageSelector.implicitHeight

            NotepadPageSelector {
                id: pageSelector
                anchors.centerIn: parent
                count: root.pageCount
                currentIndex: root.currentIndex
                occupied: root.pages.map((content, i) => (i === root.currentIndex ? textArea.text : content).length > 0)
                onPageSelected: index => root.selectPage(index)
            }

            MaterialSymbol {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                visible: root.errorText.length > 0
                text: "error"
                iconSize: Appearance.font.pixelSize.larger
                color: Appearance.colors.colError
                MouseArea {
                    id: errorHover
                    anchors.fill: parent
                    hoverEnabled: true
                }
                StyledToolTip {
                    extraVisibleCondition: errorHover.containsMouse
                    text: root.errorText
                }
            }
        }

        ScrollView {
            id: scrollView
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            ScrollBar.vertical.policy: ScrollBar.AsNeeded

            StyledTextArea { // Must be a direct child of ScrollView for proper scrolling
                id: textArea
                wrapMode: TextEdit.Wrap
                textFormat: TextEdit.PlainText
                selectByMouse: true
                persistentSelection: true
                background: null
                leftPadding: 14
                rightPadding: 14
                topPadding: 6
                bottomPadding: 10
                color: Appearance.colors.colOnLayer1
                placeholderText: Translation.tr("Write something here...")

                onTextChanged: {
                    if (!root.switching)
                        root.markDirty();
                }

                // Ctrl+1..5 jumps to a page, Ctrl+Tab / Ctrl+Shift+Tab cycles
                Keys.onPressed: event => {
                    if (!(event.modifiers & Qt.ControlModifier))
                        return;
                    if (event.key >= Qt.Key_1 && event.key < Qt.Key_1 + root.pageCount) {
                        root.selectPage(event.key - Qt.Key_1);
                    } else if (event.key === Qt.Key_Tab) {
                        root.selectPage((root.currentIndex + 1) % root.pageCount);
                    } else if (event.key === Qt.Key_Backtab) {
                        root.selectPage((root.currentIndex - 1 + root.pageCount) % root.pageCount);
                    } else {
                        return;
                    }
                    event.accepted = true;
                }
            }
        }
    }

    Timer {
        id: saveDebounce
        interval: 500
        repeat: false
        onTriggered: root.save()
    }

    // Note: calling reload() right after creation cancels the automatic load and its loadFailed signal
    FileView {
        id: noteFile
        path: Qt.resolvedUrl(Directories.sidebarNotesJsonPath)
        onLoaded: {
            try {
                const data = JSON.parse(noteFile.text());
                root.applyLoaded((data.notes ?? []).map(note => String(note?.content ?? "")), data.current);
            } catch (e) {
                // Don't overwrite a file we can't read
                console.log("[Sidebar Notepad] Couldn't parse notes file: " + e);
                root.errorText = Translation.tr("Couldn't read %1, changes won't be saved").arg(Directories.sidebarNotesJsonPath);
            }
        }
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound)
                root.migrateLegacy = true;
            else {
                console.log("[Sidebar Notepad] Error loading file: " + error);
                root.errorText = Translation.tr("Couldn't read %1, changes won't be saved").arg(Directories.sidebarNotesJsonPath);
            }
        }
        onSaved: root.errorText = ""
        onSaveFailed: error => {
            console.log("[Sidebar Notepad] Error saving file: " + error);
            root.errorText = Translation.tr("Couldn't save notes to %1").arg(Directories.sidebarNotesJsonPath);
        }
    }

    // One-time migration from the single-note text file
    FileView {
        id: legacyNoteFile
        path: root.migrateLegacy ? Qt.resolvedUrl(Directories.sidebarNotesPath) : ""
        onLoaded: {
            root.applyLoaded([legacyNoteFile.text()], 0);
            root.markDirty();
        }
        onLoadFailed: root.applyLoaded([], 0)
    }
}
