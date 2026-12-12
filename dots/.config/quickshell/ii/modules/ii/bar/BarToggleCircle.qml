import QtQuick
import QtQuick.Layouts

// A BarCircle that takes its own clicks, so they don't open the right sidebar
MouseArea {
    id: root
    property alias icon: circle.icon
    property alias value: circle.value

    Layout.alignment: Qt.AlignVCenter
    implicitWidth: circle.implicitWidth
    implicitHeight: circle.implicitHeight
    cursorShape: Qt.PointingHandCursor

    BarCircle {
        id: circle
        anchors.centerIn: parent
    }
}
