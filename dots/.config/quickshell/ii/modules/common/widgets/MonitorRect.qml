// Adapted from pctrade/end4-pC
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets

Rectangle {
    id: root

    required property var monitor
    required property int monitorIndex
    required property var monitorConfig
    required property real scaleFactor
    required property point canvasOffset
    required property var allMonitors
    property bool isSelected: false
    property var previewPositions: ({})
    property bool hasOverlap: false

    signal positionCommitted(int index, int x, int y)
    signal monitorClicked(int index)
    signal positionDragging(int index, int x, int y)

    property bool isDragging: false
    property real dragX: 0
    property real dragY: 0
    property int snappedX: 0
    property int snappedY: 0
    property real snapThreshold: 12
    property real dragThreshold: 4

    property int logW: monitorConfig?.logicalWidth(monitor) ?? 0
    property int logH: monitorConfig?.logicalHeight(monitor) ?? 0

    x: isDragging ? dragX : (previewPositions[monitor.name]?.x ?? monitor.x) * scaleFactor + canvasOffset.x
    y: isDragging ? dragY : (previewPositions[monitor.name]?.y ?? monitor.y) * scaleFactor + canvasOffset.y
    width:  logW * scaleFactor
    height: logH * scaleFactor

    radius: Appearance.rounding.small
    z: isDragging ? 100 : isSelected ? 2 : 1

    color: {
        if (monitor.disabled)             return Appearance.colors.colLayer2
        if (isDragging && hasOverlap)     return Qt.alpha(Appearance.m3colors.m3error, 0.5)
        if (isDragging)                   return Qt.alpha(Appearance.colors.colPrimaryContainer, 0.7)
        if (isSelected)                   return Appearance.colors.colPrimaryContainer
        if (hoverArea.containsMouse)      return Appearance.colors.colSecondaryContainerHover
        return Appearance.colors.colSecondaryContainer
    }

    border.color: (isDragging && hasOverlap) ? Appearance.m3colors.m3error
        : (isDragging || isSelected) ? Appearance.colors.colPrimary
        : Appearance.colors.colLayer0Border
    border.width: (isDragging || isSelected) ? 2 : 1

    Behavior on x { enabled: !isDragging; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
    Behavior on y { enabled: !isDragging; NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
    Behavior on color { ColorAnimation { duration: 150 } }

    Rectangle {
        visible: root.isDragging && !root.hasOverlap
        x: root.snappedX * root.scaleFactor + root.canvasOffset.x - root.x
        y: root.snappedY * root.scaleFactor + root.canvasOffset.y - root.y
        width: root.width
        height: root.height
        radius: root.radius
        color: "transparent"
        border.color: Appearance.colors.colPrimary
        border.width: 2
        opacity: 0.6
    }

    Column {
        anchors.centerIn: parent
        spacing: 2

        MaterialSymbol {
            anchors.horizontalCenter: parent.horizontalCenter
            text: monitor.disabled ? "desktop_access_disabled" : "desktop_windows"
            iconSize: Math.min(20, Math.min(root.width * 0.25, root.height * 0.25))
            color: monitor.disabled ? Appearance.colors.colSubtext
                : isSelected ? Appearance.colors.colOnPrimaryContainer
                : Appearance.colors.colPrimary
        }

        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: monitor?.name ?? ""
            font.pixelSize: Math.max(9, Math.min(13, root.width * 0.1))
            font.weight: Font.Medium
            color: monitor.disabled ? Appearance.colors.colSubtext
                : isSelected ? Appearance.colors.colOnPrimaryContainer
                : Appearance.colors.colOnSecondaryContainer
            elide: Text.ElideMiddle
            width: Math.min(implicitWidth, root.width - 8)
            horizontalAlignment: Text.AlignHCenter
        }

        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: `${monitor.width}x${monitor.height}`
            font.pixelSize: Math.max(8, Math.min(10, root.width * 0.08))
            color: Appearance.colors.colSubtext
            horizontalAlignment: Text.AlignHCenter
        }
    }

    function snapPosition(px, py) {
        let sx = px, sy = py
        const thresh = snapThreshold / scaleFactor
        for (let i = 0; i < allMonitors.length; i++) {
            if (i === monitorIndex) continue
            const other = allMonitors[i]
            if (other.disabled) continue
            const ow = monitorConfig.logicalWidth(other)
            const oh = monitorConfig.logicalHeight(other)
            if (Math.abs(px - other.x) < thresh)                 sx = other.x
            if (Math.abs(px - (other.x + ow)) < thresh)          sx = other.x + ow
            if (Math.abs((px + logW) - other.x) < thresh)        sx = other.x - logW
            if (Math.abs((px + logW) - (other.x + ow)) < thresh) sx = other.x + ow - logW
            if (Math.abs(py - other.y) < thresh)                 sy = other.y
            if (Math.abs(py - (other.y + oh)) < thresh)          sy = other.y + oh
            if (Math.abs((py + logH) - other.y) < thresh)        sy = other.y - logH
            if (Math.abs((py + logH) - (other.y + oh)) < thresh) sy = other.y + oh - logH
        }
        return Qt.point(sx, sy)
    }

    MouseArea {
        id: hoverArea
        anchors.fill: parent
        hoverEnabled: true
        // Disabled screens can still be selected (to re-enable them) but not dragged
        cursorShape: monitor.disabled ? Qt.PointingHandCursor
            : (root.isDragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor)

        // Dragged by hand instead of drag.target: drag.target writes x/y
        // directly, which would break their bindings for good after the first drag
        property point pressPos
        property point startPos
        // Keep the settings page (a Flickable) from taking over the drag and scrolling
        preventStealing: !monitor.disabled

        onPressed: (mouse) => {
            pressPos = mapToItem(root.parent, mouse.x, mouse.y)
            startPos = Qt.point(root.x, root.y)
        }

        onPositionChanged: (mouse) => {
            if (!pressed || monitor.disabled) return
            const p = mapToItem(root.parent, mouse.x, mouse.y)
            const dx = p.x - pressPos.x, dy = p.y - pressPos.y
            if (!root.isDragging) {
                if (Math.abs(dx) < root.dragThreshold && Math.abs(dy) < root.dragThreshold) return
                root.snappedX = monitor.x
                root.snappedY = monitor.y
                root.isDragging = true
            }
            root.dragX = startPos.x + dx
            root.dragY = startPos.y + dy
            const realX = Math.round((root.dragX - root.canvasOffset.x) / root.scaleFactor)
            const realY = Math.round((root.dragY - root.canvasOffset.y) / root.scaleFactor)
            const snapped = root.snapPosition(realX, realY)
            root.snappedX = snapped.x
            root.snappedY = snapped.y
            root.positionDragging(root.monitorIndex, root.snappedX, root.snappedY)
        }

        onReleased: {
            if (!root.isDragging) {
                root.monitorClicked(root.monitorIndex)
                return
            }
            root.isDragging = false
            if (root.snappedX === monitor.x && root.snappedY === monitor.y)
                root.monitorClicked(root.monitorIndex)
            // Always sent so the canvas clears its preview; no-op if unmoved
            root.positionCommitted(root.monitorIndex, root.snappedX, root.snappedY)
        }
    }
}
