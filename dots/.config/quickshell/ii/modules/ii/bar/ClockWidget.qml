import qs.modules.common
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Layouts

Item {
    id: root
    property bool showDate: Config.options.bar.verbose
    readonly property date now: DateTime.clock.date
    implicitWidth: rowLayout.implicitWidth
    implicitHeight: Appearance.sizes.barHeight

    RowLayout {
        id: rowLayout
        anchors.centerIn: parent
        spacing: 3

        BarCircle { // Day: sum of the big holes, clockwise from the top 1, 2, 4, 8, 16. Month: notch at its hour, December at 12
            id: dateCircle
            visible: root.showDate
            Layout.alignment: Qt.AlignVCenter

            Item {
                anchors.centerIn: parent
                width: dateCircle.implicitSize
                height: dateCircle.implicitSize

                Repeater {
                    model: 5
                    delegate: Rectangle {
                        required property int index
                        readonly property bool counts: (root.now.getDate() >> index) & 1
                        readonly property real angle: (index * 72 - 90) * Math.PI / 180
                        x: (dateCircle.implicitSize - width) / 2 + 4.8 * Math.cos(angle)
                        y: (dateCircle.implicitSize - height) / 2 + 4.8 * Math.sin(angle)
                        width: counts ? 4.2 : 1.4
                        height: width
                        radius: width / 2
                        antialiasing: true
                        color: "black" // Only the alpha matters
                    }
                }

                Item {
                    anchors.fill: parent
                    rotation: (root.now.getMonth() + 1) * 30

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: -1 // Open on the edge
                        width: 2.5
                        height: 3
                        radius: width / 2
                        antialiasing: true
                        color: "black" // Only the alpha matters
                    }
                }
            }
        }

        StyledText {
            visible: root.showDate
            Layout.rightMargin: 8
            font.pixelSize: Appearance.font.pixelSize.small
            color: Appearance.colors.colOnLayer1
            text: Qt.locale().toString(root.now, "ddd")
        }

        BarCircle {
            id: clockCircle
            Layout.alignment: Qt.AlignVCenter

            Item {
                anchors.centerIn: parent
                width: clockCircle.implicitSize
                height: clockCircle.implicitSize

                Repeater { // Clock hands
                    model: [
                        { thickness: 2.2, length: 5, angle: (root.now.getHours() % 12 + root.now.getMinutes() / 60) * 30 },
                        { thickness: 1.5, length: 7.5, angle: root.now.getMinutes() * 6 },
                    ]
                    delegate: Rectangle {
                        required property var modelData
                        x: (clockCircle.implicitSize - width) / 2
                        y: clockCircle.implicitSize / 2 - height
                        width: modelData.thickness
                        height: modelData.length
                        radius: width / 2
                        rotation: modelData.angle
                        transformOrigin: Item.Bottom
                        antialiasing: true
                        color: "black" // Only the alpha matters
                    }
                }
            }
        }

        StyledText {
            font.pixelSize: Appearance.font.pixelSize.small
            color: Appearance.colors.colOnLayer1
            text: DateTime.time
        }
    }
}
