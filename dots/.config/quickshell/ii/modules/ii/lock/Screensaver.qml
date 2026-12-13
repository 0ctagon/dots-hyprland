import QtQuick
import qs
import qs.modules.common

/**
 * Lock screen screensaver: dims the lock screen and runs an effect.
 * Only the selected effect is instantiated, and only while visible.
 */
Item {
    id: root
    property bool active: false
    property bool aimAtCorner: false // See ScreensaverBounce
    // Start with three corners marked, to try the finale
    property bool nearlyWon: false

    // Corners the bounce cat has hit, kept here so they survive the screensaver waking
    // and sleeping; cleared on the next lock
    property list<string> markedCorners: []
    Connections {
        target: GlobalStates
        function onScreenLockedChanged() {
            if (GlobalStates.screenLocked)
                root.markedCorners = [];
        }
    }
    Component.onCompleted: {
        if (nearlyWon)
            root.markedCorners = ["tl", "tr", "bl"];
    }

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
            aimAtCorner: root.aimAtCorner
            markedCorners: root.markedCorners
            onCornerHit: corner => {
                if (!root.markedCorners.includes(corner))
                    root.markedCorners = root.markedCorners.concat([corner]);
            }
        }
    }
}
