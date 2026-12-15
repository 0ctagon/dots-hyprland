import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.models.hyprland

ContentPage {
    id: page
    forceWidth: true

    MonitorConfig {
        id: monitorConfig
    }

    readonly property int selectedIndex: Math.min(monitorCanvas.selectedIndex, Math.max(0, monitorConfig.monitors.length - 1))
    readonly property var selected: monitorConfig.monitors[selectedIndex] ?? null
    readonly property int enabledCount: monitorConfig.monitors.filter(m => !m.disabled).length

    ContentSection {
        icon: "monitor"
        title: Translation.tr("Displays")

        MonitorCanvas {
            id: monitorCanvas
            Layout.fillWidth: true
            monitorConfig: monitorConfig

            // Help shown on hover, top right of the canvas
            MaterialSymbol {
                anchors {
                    top: parent.top
                    right: parent.right
                    margins: 8
                }
                text: "info"
                iconSize: Appearance.font.pixelSize.larger
                color: infoHover.containsMouse ? Appearance.colors.colOnLayer1 : Appearance.colors.colSubtext

                MouseArea {
                    id: infoHover
                    anchors.fill: parent
                    hoverEnabled: true

                    StyledToolTip {
                        extraVisibleCondition: infoHover.containsMouse
                        text: Translation.tr("Drag screens to arrange them. Changes are saved to ~/.config/hypr/monitors.lua and applied by reloading Hyprland.")
                    }
                }
            }
        }

        // Screen picker, same as clicking a screen on the canvas
        ConfigSelectionArray {
            visible: monitorConfig.monitors.length > 1
            Layout.topMargin: 4
            currentValue: page.selectedIndex
            onSelected: newValue => monitorCanvas.selectedIndex = newValue
            options: monitorConfig.monitors.map((m, i) => ({
                        displayName: m.name,
                        icon: m.disabled ? "desktop_access_disabled" : (/^(eDP|LVDS|DSI)-/.test(m.name) ? "laptop" : "desktop_windows"),
                        value: i
                    }))
        }

        // Rebuilt when the selection changes or monitors are re-read, so the
        // controls' bindings (broken by user interaction) pick up fresh values
        Loader {
            id: detailLoader
            Layout.fillWidth: true
            property string key: `${page.selected?.name ?? ""}#${monitorConfig.revision}`
            onKeyChanged: {
                active = false;
                active = page.selected !== null;
            }
            active: page.selected !== null
            sourceComponent: monitorDetails
        }
    }

    Component {
        id: monitorDetails

        ColumnLayout {
            id: details
            readonly property int idx: page.selectedIndex
            readonly property var mon: page.selected
            spacing: 4

            ContentSubsection {
                title: `${details.mon.name} · ${details.mon.description}`

                ConfigSwitch {
                    buttonIcon: "tv_off"
                    text: Translation.tr("Enabled")
                    // Don't allow turning off the last enabled screen
                    enabled: details.mon.disabled || page.enabledCount > 1
                    checked: !details.mon.disabled
                    onCheckedChanged: {
                        if (checked === !details.mon.disabled)
                            return;
                        monitorConfig.updateMonitor(details.idx, {
                            disabled: !checked
                        });
                    }
                }

                ConfigComboBox {
                    Layout.fillWidth: true
                    buttonIcon: "aspect_ratio"
                    text: Translation.tr("Resolution & refresh rate")
                    textRole: "display"
                    model: details.mon.availableModes.map(mode => ({
                                display: mode,
                                value: mode
                            }))
                    currentValue: details.mon.currentMode
                    onSelected: newValue => {
                        const parts = newValue.match(/(\d+)x(\d+)@([\d.]+)Hz/);
                        if (!parts)
                            return;
                        const width = parseInt(parts[1]);
                        const height = parseInt(parts[2]);
                        monitorConfig.updateMonitor(details.idx, {
                            currentMode: newValue,
                            width: width,
                            height: height,
                            refreshRate: parseFloat(parts[3]),
                            // Keep the scale valid for the new resolution
                            scale: monitorConfig.nearestValidScale(width, height, details.mon.scale)
                        });
                    }
                }

                ConfigStepper {
                    readonly property var scales: monitorConfig.validScales(details.mon.width, details.mon.height)
                    icon: "zoom_in"
                    text: Translation.tr("Scale")
                    // Only scales Hyprland accepts for this resolution
                    options: scales.map(s => ({
                                display: `${Math.round(s * 10000) / 100}%`,
                                value: s
                            }))
                    // Index of the closest valid scale, from the list already computed
                    currentIndex: scales.reduce((best, s, i) => Math.abs(s - details.mon.scale) < Math.abs(scales[best] - details.mon.scale) ? i : best, 0)
                    onSelected: newValue => {
                        if (Math.abs(newValue - details.mon.scale) < 0.0001)
                            return;
                        monitorConfig.updateMonitor(details.idx, {
                            scale: newValue
                        });
                    }
                }

                ConfigSpinBox {
                    icon: "swap_horiz"
                    text: Translation.tr("Position X")
                    value: details.mon.x
                    from: 0
                    to: 16384
                    stepSize: 10
                    onValueChanged: {
                        if (value === details.mon.x)
                            return;
                        monitorConfig.updateMonitor(details.idx, {
                            x: value
                        });
                    }
                }

                ConfigSpinBox {
                    icon: "swap_vert"
                    text: Translation.tr("Position Y")
                    value: details.mon.y
                    from: 0
                    to: 16384
                    stepSize: 10
                    onValueChanged: {
                        if (value === details.mon.y)
                            return;
                        monitorConfig.updateMonitor(details.idx, {
                            y: value
                        });
                    }
                }
            }

            ContentSubsection {
                title: Translation.tr("Orientation")

                ConfigSelectionArray {
                    currentValue: details.mon.transform
                    onSelected: newValue => {
                        monitorConfig.updateMonitor(details.idx, {
                            transform: newValue
                        });
                    }
                    options: [
                        {
                            displayName: Translation.tr("Normal"),
                            icon: "screen_rotation_alt",
                            value: 0
                        },
                        {
                            displayName: "90°",
                            icon: "rotate_90_degrees_cw",
                            value: 1
                        },
                        {
                            displayName: "180°",
                            icon: "screen_rotation",
                            value: 2
                        },
                        {
                            displayName: "270°",
                            icon: "rotate_90_degrees_ccw",
                            value: 3
                        }
                    ]
                }
            }
        }
    }
}
