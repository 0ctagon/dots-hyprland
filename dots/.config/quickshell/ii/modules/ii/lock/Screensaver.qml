import QtQuick
import qs.modules.common

/**
 * Lock screen screensaver: dims the lock screen and runs an effect.
 * Only the selected effect is instantiated, and only while visible.
 */
Item {
    id: root
    property bool active: false

    opacity: active ? 1 : 0
    visible: opacity > 0
    Behavior on opacity {
        NumberAnimation {
            duration: root.active ? 900 : 250
            easing.type: Easing.InOutQuad
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: 0.8
    }

    Loader {
        anchors.fill: parent
        active: root.visible
        sourceComponent: {
            switch (Config.options.lock.screensaver.effect) {
            case "bounce":
            default:
                return bounceEffect;
            }
        }
    }

    Component {
        id: bounceEffect
        ScreensaverBounce {
            speed: Config.options.lock.screensaver.speed
        }
    }
}
