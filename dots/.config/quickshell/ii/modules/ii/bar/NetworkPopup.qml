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

        StyledPopupValueRow {
            visible: NetworkUsage.available
            icon: "settings_ethernet"
            label: Translation.tr("Interface:")
            value: NetworkUsage.interfaceName
        }

        StyledPopupValueRow {
            visible: NetworkUsage.signalDbm !== 0
            icon: "network_wifi"
            label: Translation.tr("Signal:")
            value: `${NetworkUsage.signalDbm} dBm`
        }

        StyledPopupValueRow {
            visible: NetworkUsage.linkRxBitrate > 0
            icon: "speed"
            label: Translation.tr("Link:")
            value: NetworkUsage.linkRxBitrate === NetworkUsage.linkTxBitrate
                ? NetworkUsage.formatBitrate(NetworkUsage.linkRxBitrate)
                : `↓${NetworkUsage.formatBitrate(NetworkUsage.linkRxBitrate)} ↑${NetworkUsage.formatBitrate(NetworkUsage.linkTxBitrate)}`
        }
    }
}
