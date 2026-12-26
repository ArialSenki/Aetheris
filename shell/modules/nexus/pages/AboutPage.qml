import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import Quickshell
import qs.modules.nexus
import Caelestia
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.services
import qs.utils
import qs.modules.nexus.common

PageBase {
    id: root

    property string quickshellVersion
    readonly property string cliVersion: Maintenance.data.versions?.[1] ?? ""
    readonly property string systemReport: [
        "Aetheris " + (Maintenance.data.versions?.[0] || CUtils.version),
        "CLI " + (cliVersion || "—"), "Quickshell " + (quickshellVersion || "—"),
        "Qt " + CUtils.qtVersion, "Hyprland " + (Maintenance.data.versions?.[2] || "—"),
        SysInfo.osPrettyName || SysInfo.osName, "Kernel " + SysInfo.kernel,
        ...((DisplayState.snapshot?.monitors ?? []).map(m => m.name + " · " + m.mode + " · " + Math.round(m.scale * 100) + " %"))
    ].filter(Boolean).join("\n")
    property Timer copied: Timer { interval: 2500 }
    Component.onCompleted: Maintenance.refresh()

    title: Tr.tr("About")

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        // e.g. "Quickshell 0.3.0 (revision ...)"
        Process {
            running: true
            command: ["quickshell", "--version"]
            stdout: StdioCollector {
                onStreamFinished: root.quickshellVersion = text.trim().split(" ")[1] ?? ""
            }
        }

        // Use the active palette (including previews) behind the original artwork.
        ConnectedRect {
            id: banner
            objectName: "aboutBanner"
            readonly property color baseTone: Colours.palette.m3surfaceContainer
            readonly property color accent: Colours.palette.m3primary
            readonly property color secondary: Colours.palette.m3secondary
            function wash(ink: color, weight: real): color {
                const tint = Qt.tint(baseTone, Qt.alpha(ink, Colours.light ? weight * 0.53 : weight));
                return Qt.alpha(tint, banner.color.a);
            }
            // Check the whole gradient, including its brightest accent.
            // Keep the theme's text inks whenever they already read well.
            function linear(channel: real): real {
                return channel <= 0.04045 ? channel / 12.92 : Math.pow((channel + 0.055) / 1.055, 2.4);
            }
            function luminance(c: color): real {
                return 0.2126 * linear(c.r) + 0.7152 * linear(c.g) + 0.0722 * linear(c.b);
            }
            readonly property var tones: [wash(secondary, 0.10), wash(accent, 0.22),
                                          wash(accent, 0.13), wash(secondary, 0.08)]
            readonly property var levels: tones.map(tone => luminance(tone))
            readonly property real darkest: Math.min(...levels)
            readonly property real brightest: Math.max(...levels)
            function readable(ink: color): color {
                const darkRatio = (darkest + 0.05) / 0.05;
                const lightRatio = 1.05 / (brightest + 0.05);
                const target = lightRatio > darkRatio ? "white" : "black";
                for (let step = 0; step < 20; ++step) {
                    const trial = step === 0 ? ink : Qt.tint(ink, Qt.alpha(target, step / 20));
                    const l = luminance(trial);
                    if (Math.max((l + 0.05) / (brightest + 0.05), (darkest + 0.05) / (l + 0.05)) >= 4.52)
                        return trial;
                }
                return target;
            }
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: banner.tones[0] }
                GradientStop { position: 0.35; color: banner.tones[1] }
                GradientStop { position: 0.76; color: banner.tones[2] }
                GradientStop { position: 1; color: banner.tones[3] }
            }
            Layout.fillWidth: true
            first: true
            last: true
            implicitHeight: hero.implicitHeight + Tokens.padding.extraLarge * 2

            RowLayout {
                id: hero

                anchors.centerIn: parent
                spacing: Tokens.spacing.extraLarge

                AnimatedLogo {
                    id: emblem
                    objectName: "aboutEmblem"
                    Connections {
                        target: root.nState
                        enabled: root.sectionIndex === root.nState.currentPageIdx
                        function onSectionReselected(): void { Qt.callLater(emblem.showMark); }
                    }
                    visible: root.cappedWidth >= 570
                    Layout.preferredWidth: implicitWidth
                    Layout.preferredHeight: implicitHeight
                }

                ColumnLayout {
                    spacing: Tokens.spacing.extraSmall
                    StyledText {
                        text: "Aetheris Desktop"
                        color: banner.readable(Colours.palette.m3onSurface)
                        font: Tokens.font.headline.builders.large.width(110).build()
                    }
                    StyledText {
                        text: [CUtils.version ? "v" + CUtils.version : "", SysInfo.osPrettyName || SysInfo.osName].filter(Boolean).join("  ·  ")
                        color: banner.readable(Colours.palette.m3onSurfaceVariant)
                        font: Tokens.font.body.medium
                    }
                }
            }
        }

        SelectRow {
            objectName: "desktopLogo"
            first: true
            last: true
            label: "Logotipo del escritorio"
            subtext: SysInfo.customLogo ? "Se conserva tu icono personalizado" : "Barra, panel y pantalla de bloqueo"
            enabled: !SysInfo.customLogo
            fallbackText: "Personalizado"
            menuItems: SysInfo.distroLogo ? [ether, orbit, monogram, distro] : [ether, orbit, monogram]
            active: SysInfo.customLogo ? null : !SysInfo.isDefaultLogo ? distro :
                SysInfo.ether ? ether : SysInfo.logoChoice === "aetheris-a" ? monogram : orbit
            onSelected: item => GlobalConfig.general.logo = item.value

            MenuItem { id: ether; text: "Éter"; icon: "auto_awesome"; value: "eter" }
            MenuItem { id: orbit; text: "Órbita"; icon: "public"; value: "aetheris" }
            MenuItem { id: monogram; text: "Monograma"; icon: "title"; value: "aetheris-a" }
            MenuItem { id: distro; text: SysInfo.osName || "Sistema"; icon: "computer"; value: "distro" }
        }

        GridLayout {
            Layout.fillWidth: true
            Layout.topMargin: Tokens.spacing.medium
            columns: root.cappedWidth >= 810 ? 2 : 1
            columnSpacing: Tokens.spacing.medium
            rowSpacing: Tokens.spacing.medium

            ColumnLayout {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.alignment: Qt.AlignTop
                spacing: Tokens.spacing.extraSmall / 2

                // System
                SectionHeader {
                    first: true
                    text: Tr.tr("System")
                }

                InfoRow {
                    first: true
                    label: Tr.tr("Hostname")
                    value: SysInfo.hostname
                }

                InfoRow {
                    label: Tr.trCtx("Device", "system model name")
                    value: SysInfo.device || "Sin datos"
                }

                InfoRow {
                    label: Tr.tr("Distro")
                    value: SysInfo.osPrettyName || SysInfo.osName
                }

                InfoRow {
                    label: Tr.tr("Kernel")
                    value: SysInfo.kernel
                }

                InfoRow {
                    last: true
                    // TRANSLATORS: BIOS or UEFI firmware version
                    label: Tr.tr("Firmware")
                    value: SysInfo.firmware || "Sin datos"
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.alignment: Qt.AlignTop
                spacing: Tokens.spacing.extraSmall / 2

                // Software
                SectionHeader {
                    first: true
                    text: Tr.tr("Software")
                }

                InfoRow {
                    first: true
                    label: "Aetheris Shell"
                    value: Maintenance.data.versions?.[0] || CUtils.version || "…"
                }

                InfoRow {
                    label: "Aetheris CLI"
                    value: root.cliVersion || (Maintenance.busy ? "…" : "Sin datos")
                }

                InfoRow {
                    label: "Quickshell"
                    value: root.quickshellVersion || "…"
                }

                InfoRow {
                    label: "Qt"
                    value: CUtils.qtVersion || "…"
                }

                InfoRow {
                    last: true
                    label: "Sesión gráfica"
                    value: SysInfo.wm || "Sin datos"
                }
            }
        }

        SectionHeader { text: "Diagnóstico" }
        RowButton {
            first: true
            last: true
            text: root.copied.running ? "Resumen copiado" : "Copiar resumen técnico"
            subtext: "Versiones, resolución y escala de cada pantalla"
            icon: root.copied.running ? "check" : "content_copy"
            disabled: !root.quickshellVersion || !root.cliVersion
            onClicked: {
                Quickshell.clipboardText = root.systemReport;
                root.copied.restart();
            }
        }
        SectionHeader { text: "Proyecto" }
        RowButton {
            first: true
            last: true
            icon: "code"
            text: "Caelestia Shell"
            subtext: "Proyecto de origen de Aetheris"
            trailingIcon: "open_in_new"
            onClicked: Qt.openUrlExternally("https://github.com/caelestia-dots/shell")
        }
    }
}
