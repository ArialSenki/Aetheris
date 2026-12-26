pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as QQC
import qs.utils
import QtQuick.Layouts
import Quickshell.Services.UPower
import Caelestia.Config
import Caelestia.I18n
import Caelestia.Services
import qs.components
import qs.components.controls
import qs.services
import qs.modules.dashboard.performance

Item {
    id: root

    signal configure
    property bool selected: true
    property real availableHeight: 900
    property bool expanded
    readonly property var details: detailsLoader.item as Equipo
    readonly property bool canExpand: !placeholder.active && selected && visible

    implicitWidth: placeholder.active ? Tokens.sizes.dashboard.perfPlaceholderWidth : Math.max(720, content.implicitWidth)
    implicitHeight: placeholder.active ? placeholder.implicitHeight + Tokens.padding.extraLarge * 2 : Math.min(availableHeight, body.implicitHeight)

    Loader {
        id: placeholder

        anchors.centerIn: parent
        active: !Config.dashboard.performance.showCpu && !(Config.dashboard.performance.showGpu && Gpu.type !== GpuType.None) && !Config.dashboard.performance.showMemory && !Config.dashboard.performance.showStorage && !Config.dashboard.performance.showNetwork && !(!!UPower.displayDevice?.isLaptopBattery && Config.dashboard.performance.showBattery)
        asynchronous: true

        sourceComponent: ColumnLayout {
            spacing: Tokens.spacing.medium

            MaterialIcon {
                Layout.alignment: Qt.AlignHCenter
                text: "tune"
                fontStyle: Tokens.font.icon.builders.extraLarge.scale(2).build()
                color: Colours.palette.m3onSurfaceVariant
            }

            StyledText {
                Layout.topMargin: -Tokens.spacing.small
                Layout.alignment: Qt.AlignHCenter
                text: Tr.tr("No widgets enabled")
                font: Tokens.font.title.large
                color: Colours.palette.m3onSurface
            }

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                text: "Elige qué sensores mostrar en Paneles."
                font: Tokens.font.body.small
                color: Colours.palette.m3onSurfaceVariant
            }

            IconTextButton {
                Layout.alignment: Qt.AlignHCenter
                text: "Configurar paneles"
                icon: "tune"
                type: IconTextButton.Tonal
                Accessible.role: Accessible.Button
                Accessible.name: text
                Accessible.onPressAction: if (enabled) clicked()
                activeFocusOnTab: true
                Keys.onReturnPressed: event => { if (!event.isAutoRepeat) clicked(); }
                Keys.onSpacePressed: event => { if (!event.isAutoRepeat) clicked(); }
                onClicked: root.configure()
            }
        }
    }

    Flickable {
        id: viewport
        anchors.fill: parent
        interactive: contentHeight > height + 1
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        contentWidth: width
        contentHeight: body.implicitHeight
        clip: true
        visible: !placeholder.active
        QQC.ScrollBar.vertical: StyledScrollBar { flickable: viewport }

        ColumnLayout {
            id: body
            width: parent.width
            spacing: Tokens.spacing.medium
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Tokens.padding.medium
                Layout.rightMargin: Tokens.padding.medium
                spacing: Tokens.spacing.medium
                MaterialIcon {
                    text: "computer"
                    fontStyle: Tokens.font.icon.large
                    color: Colours.palette.m3primary
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    StyledText {
                        Layout.fillWidth: true
                        text: SysInfo.hostname || "Mi equipo"
                        textFormat: Text.PlainText
                        font: Tokens.font.title.large
                        elide: Text.ElideRight
                    }
                    StyledText {
                        Layout.fillWidth: true
                        text: [SysInfo.osPrettyName || SysInfo.osName, SysInfo.boardName, SysInfo.uptimeShort ? "En uso " + SysInfo.uptimeShort : ""].filter(Boolean).join("  ·  ")
                        textFormat: Text.PlainText
                        font: Tokens.font.body.small
                        elide: Text.ElideRight
                        color: Colours.palette.m3onSurfaceVariant
                    }
                }
                IconTextButton {
                    objectName: "dashboardDeviceDetails"
                    icon: root.expanded ? "expand_less" : "expand_more"
                    type: IconTextButton.Tonal
                    text: root.expanded ? "Menos detalles" : "Más detalles"
                    isRound: true
                    activeFocusOnTab: true
                    stateLayer.manualHoverOverride: activeFocus
                    Accessible.role: Accessible.Button
                    Accessible.name: text
                    Accessible.onPressAction: if (enabled) clicked()
                    Keys.onReturnPressed: event => { if (!event.isAutoRepeat) clicked(); }
                    Keys.onSpacePressed: event => { if (!event.isAutoRepeat) clicked(); }
                    onClicked: {
                        if (!root.canExpand) return;
                        root.expanded = !root.expanded;
                        if (!root.expanded)
                            viewport.contentY = 0;
                    }
                }
            }

            RowLayout {
                id: content

                Layout.fillWidth: true
                spacing: Tokens.spacing.medium
                visible: !placeholder.active

                ColumnLayout {
                    id: mainColumn

                    Layout.fillWidth: true
                    spacing: Tokens.spacing.medium

                    RowLayout {
                        spacing: Tokens.spacing.medium
                        visible: cpuCard.active || gpuCard.active

                        WrappedLoader {
                            id: cpuCard

                            active: Config.dashboard.performance.showCpu

                            sourceComponent: HeroCard {
                                icon: "memory"
                                label: Tr.tr("CPU")
                                subLabel: Cpu.name
                                usage: Cpu.percentage
                                temperature: Cpu.temperature
                                accent: Colours.palette.m3primary

                                ServiceRef {
                                    service: root.selected ? Cpu : null
                                }
                            }
                        }

                        WrappedLoader {
                            id: gpuCard

                            active: Config.dashboard.performance.showGpu && Gpu.type !== GpuType.None

                            sourceComponent: HeroCard {
                                icon: "desktop_windows"
                                label: Tr.tr("GPU")
                                subLabel: Gpu.name || (Gpu.detecting ? Tr.tr("Detecting GPU...") : Tr.trCtx("None", "GPU name"))
                                usage: root.details?.gpuReady ? root.details.gpu["utilization.gpu"] / 100 : Gpu.percentage
                                temperature: root.details?.gpuReady ? root.details.gpu["temperature.gpu"] : Gpu.temperature
                                accent: Colours.palette.m3secondary

                                ServiceRef {
                                    service: root.selected && !root.details?.gpuReady ? Gpu : null
                                }
                            }
                        }
                    }

                    RowLayout {
                        spacing: Tokens.spacing.medium
                        visible: storageCard.active || networkCard.active || memoryCard.active

                        WrappedLoader {
                            id: storageCard

                            active: Config.dashboard.performance.showStorage
                            sourceComponent: StorageCard {}
                        }

                        WrappedLoader {
                            id: networkCard

                            active: Config.dashboard.performance.showNetwork
                            sourceComponent: NetworkCard {}
                        }

                        WrappedLoader {
                            id: memoryCard

                            active: Config.dashboard.performance.showMemory
                            sourceComponent: MemoryCard {}
                        }
                    }
                }

                WrappedLoader {
                    Layout.fillWidth: false
                    active: !!UPower.displayDevice?.isLaptopBattery && Config.dashboard.performance.showBattery
                    sourceComponent: BatteryTank {}
                }
            }

            Loader {
                id: detailsLoader
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                visible: active
                active: root.expanded && !placeholder.active
                sourceComponent: Equipo {
                    sampling: root.expanded && root.canExpand
                }
            }
        }
    }

    component WrappedLoader: Loader {
        Layout.fillWidth: true
        Layout.fillHeight: true
        visible: active
    }
}
