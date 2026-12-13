import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

/**
 * Shows the lock screen screensaver without locking, to try effects.
 * `qs -c ii ipc call screensaver preview`; any key, click or mouse move closes it.
 * `previewCorner` instead sends the bounce cat straight into a corner, and `previewFinale`
 * into the last one of four.
 */
Scope {
    id: root
    property bool shown: false
    property bool aimAtCorner: false
    property bool nearlyWon: false

    IpcHandler {
        target: "screensaver"
        function preview(): void {
            root.aimAtCorner = false;
            root.nearlyWon = false;
            root.shown = true;
        }
        function previewCorner(): void {
            root.aimAtCorner = true;
            root.nearlyWon = false;
            root.shown = true;
        }
        function previewFinale(): void {
            root.aimAtCorner = true;
            root.nearlyWon = true;
            root.shown = true;
        }
        function close(): void {
            root.shown = false;
        }
    }

    Variants {
        model: root.shown ? Quickshell.screens : []
        delegate: PanelWindow {
            required property var modelData
            screen: modelData
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "quickshell:screensaverPreview"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            MouseArea {
                anchors.fill: parent
                focus: true
                hoverEnabled: true
                cursorShape: Qt.BlankCursor
                property point anchor: Qt.point(-1, -1)
                Keys.onPressed: root.shown = false
                onPressed: root.shown = false
                onPositionChanged: mouse => {
                    if (anchor.x < 0) {
                        anchor = Qt.point(mouse.x, mouse.y);
                        return;
                    }
                    if (Math.hypot(mouse.x - anchor.x, mouse.y - anchor.y) >= 12)
                        root.shown = false;
                }
                Component.onCompleted: forceActiveFocus()

                Screensaver {
                    anchors.fill: parent
                    active: true
                    aimAtCorner: root.aimAtCorner
                    nearlyWon: root.nearlyWon
                }
            }
        }
    }
}
