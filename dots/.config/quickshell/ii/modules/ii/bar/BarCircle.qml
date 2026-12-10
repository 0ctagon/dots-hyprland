import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import QtQuick

// The bar's filled circle with an icon cut out of it. Same look as the one in Resource.
// For something else than a Material symbol, give it a child: its opaque parts get cut out.
ClippedFilledCircularProgress {
    id: root
    property string icon
    property color color: Appearance.colors.colOnSecondaryContainer

    value: 1
    implicitSize: 20
    lineWidth: Appearance.rounding.unsharpen
    enableAnimation: false
    accountForLightBleeding: value < 1 // A full circle reaches the edge
    colPrimary: value > 0 ? color : "transparent" // Otherwise the stroke leaves a sliver at 0
    colSecondary: ColorUtils.transparentize(color, 0.5)

    Item {
        anchors.centerIn: parent
        width: root.implicitSize
        height: root.implicitSize

        MaterialSymbol {
            anchors.centerIn: parent
            font.weight: Font.DemiBold
            fill: 1
            text: root.icon
            iconSize: Appearance.font.pixelSize.normal
        }
    }
}
