import qs.modules.common
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Layouts

StyledPopup {
    id: root

    // Helper function to format KB to GB
    function formatKB(kb) {
        return (kb / (1024 * 1024)).toFixed(1) + " GB";
    }

    Row {
        anchors.centerIn: parent
        spacing: 12

        Column {
            anchors.top: parent.top
            spacing: 8

            StyledPopupHeaderRow {
                icon: "planner_review"
                label: "CPU"
            }
            Column {
                spacing: 4
                StyledPopupValueRow {
                    icon: "bolt"
                    label: Translation.tr("Load:")
                    value: `${Math.round(ResourceUsage.cpuUsage * 100)}%`
                }
            }
        }

        Column {
            anchors.top: parent.top
            spacing: 8

            StyledPopupHeaderRow {
                icon: "memory"
                label: "RAM"
            }
            Column {
                spacing: 4
                StyledPopupValueRow {
                    icon: "clock_loader_60"
                    label: Translation.tr("Used:")
                    value: root.formatKB(ResourceUsage.memoryUsed)
                }
                StyledPopupValueRow {
                    icon: "check_circle"
                    label: Translation.tr("Free:")
                    value: root.formatKB(ResourceUsage.memoryFree)
                }
                StyledPopupValueRow {
                    icon: "empty_dashboard"
                    label: Translation.tr("Total:")
                    value: root.formatKB(ResourceUsage.memoryTotal)
                }
            }
        }


        Column {
            visible: ResourceUsage.swapTotal > 0
            anchors.top: parent.top
            spacing: 8

            StyledPopupHeaderRow {
                icon: "swap_horizontal_circle"
                label: "Swap"
            }
            Column {
                spacing: 4
                StyledPopupValueRow {
                    icon: "clock_loader_60"
                    label: Translation.tr("Used:")
                    value: root.formatKB(ResourceUsage.swapUsed)
                }
                StyledPopupValueRow {
                    icon: "check_circle"
                    label: Translation.tr("Free:")
                    value: root.formatKB(ResourceUsage.swapFree)
                }
                StyledPopupValueRow {
                    icon: "empty_dashboard"
                    label: Translation.tr("Total:")
                    value: root.formatKB(ResourceUsage.swapTotal)
                }
            }
        }

        Column {
            visible: Config.options.bar.resources.showNetwork
            anchors.top: parent.top
            spacing: 8

            StyledPopupHeaderRow {
                icon: "import_export"
                label: Translation.tr("Network")
            }
            Column {
                spacing: 4
                StyledPopupValueRow {
                    icon: "arrow_downward"
                    label: Translation.tr("Download:")
                    value: NetworkUsage.formatSpeed(NetworkUsage.downloadSpeed)
                }
                StyledPopupValueRow {
                    icon: "arrow_upward"
                    label: Translation.tr("Upload:")
                    value: NetworkUsage.formatSpeed(NetworkUsage.uploadSpeed)
                }
                StyledPopupValueRow {
                    icon: "download"
                    label: Translation.tr("Received:")
                    value: NetworkUsage.formatBytes(NetworkUsage.totalReceived)
                }
                StyledPopupValueRow {
                    icon: "upload"
                    label: Translation.tr("Sent:")
                    value: NetworkUsage.formatBytes(NetworkUsage.totalSent)
                }
            }
        }
    }
}
