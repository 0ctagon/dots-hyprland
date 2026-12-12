import qs.modules.common
import qs.modules.common.widgets
import qs.services
import qs.modules.ii.sidebarRight.notifications
import Qt5Compat.GraphicalEffects
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: root
    radius: Appearance.rounding.normal
    color: Appearance.colors.colLayer1
    clip: true

    readonly property real desiredHeight: notificationList.desiredHeight + notificationList.anchors.margins * 2

    NotificationList {
        id: notificationList
        anchors.fill: parent
        anchors.margins: 5
    }
}
