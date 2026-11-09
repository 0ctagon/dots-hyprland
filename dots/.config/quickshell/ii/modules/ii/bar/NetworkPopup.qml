import qs.modules.common
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Layouts

StyledPopup {
    id: root

    ColumnLayout {
        anchors.centerIn: parent
        spacing: 4

        StyledPopupHeaderRow {
            icon: Network.materialSymbol
            label: Translation.tr("Network")
        }

        StyledPopupValueRow {
            icon: Network.ethernet ? "lan" : "wifi"
            label: Network.ethernet ? Translation.tr("Ethernet:") : Translation.tr("Wi-Fi:")
            // networkName is the first active connection, which may be the loopback or a VPN when Wi-Fi is down
            value: Network.ethernet ? Network.networkName : (Network.active?.ssid ?? Translation.tr("Not connected"))
        }

        StyledPopupValueRow {
            visible: Network.vpn
            icon: "vpn_lock"
            label: Translation.tr("VPN:")
            value: Network.vpnNames.join(", ")
        }
    }
}
