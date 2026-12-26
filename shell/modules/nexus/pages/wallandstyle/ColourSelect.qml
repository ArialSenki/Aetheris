pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.services
import qs.modules.nexus.common

PageBase {
    id: root

    title: Tr.tr("Colours")
    isSubPage: true
    summary: "Paleta de Aetheris y opacidad de los paneles"

    property var palettes: []
    property string pending
    property string error
    readonly property string current: Colours.scheme + "/" + Colours.flavour

    function decode(text: string): var {
        const choices = [];
        for (const [name, flavours] of Object.entries(JSON.parse(text))) {
            for (const [flavour, colours] of Object.entries(flavours)) {
                const tones = [colours.primary, colours.secondary, colours.tertiary, colours.surface];
                if (!tones.every(t => /^[0-9a-f]{6}$/i.test(t)))
                    continue;
                const title = name === "caelestia" ? "Aetheris" : name === "dynamic" ? "Del fondo" : name.charAt(0).toUpperCase() + name.slice(1);
                const suffix = ({default: "", soft: "Suave", medium: "Medio", hard: "Intenso"})[flavour] ?? flavour;
                choices.push({name, flavour, label: title + (suffix ? " · " + suffix : ""), key: name + "/" + flavour, tones});
            }
        }
        return choices.sort((a, b) => a.label.localeCompare(b.label));
    }

    function apply(choice: var): void {
        if (pending || choice.key === current)
            return;
        error = "";
        pending = choice.key;
        deadline.restart();
        // Keep the theme update alive if the user leaves this page.
        Quickshell.execDetached(["aetheris", "scheme", "set", "--notify", "-n", choice.name, "-f", choice.flavour]);
    }

    onCurrentChanged: {
        if (pending && current === pending) {
            deadline.stop();
            pending = "";
        }
    }

    property Timer deadline: Timer {
        interval: 6000
        onTriggered: {
            root.pending = "";
            root.error = "No se pudo confirmar la paleta. Vuelve a intentarlo.";
        }
    }

    property Process discover: Process {
        running: true
        command: ["aetheris", "scheme", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.palettes = root.decode(text);
                } catch (_) {
                    root.palettes = [];
                }
            }
        }
    }

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        SectionHeader { first: true; text: "Paleta" }
        StyledText {
            Layout.fillWidth: true
            Layout.bottomMargin: Tokens.spacing.small
            wrapMode: Text.Wrap
            font: Tokens.font.body.small
            color: root.error ? Colours.palette.m3error : Colours.palette.m3onSurfaceVariant
            text: root.error || (root.pending ? "Aplicando la paleta…" : root.discover.running ? "Buscando paletas…" : "Las paletas que solo tienen una variante clara u oscura también cambian el modo.")
        }
        RowButton {
            visible: !root.discover.running && !root.palettes.length
            first: true
            last: true
            icon: "refresh"
            text: "Volver a cargar las paletas"
            onClicked: root.discover.running = true
        }
        GridLayout {
            Layout.fillWidth: true
            columns: Math.max(1, Math.min(4, Math.floor(root.cappedWidth / 180)))
            uniformCellWidths: true
            rowSpacing: Tokens.spacing.small
            columnSpacing: Tokens.spacing.small
            Repeater {
                model: root.palettes
                ConnectedRect {
                    id: swatch
                    required property var modelData
                    readonly property bool chosen: root.current === modelData.key
                    first: true
                    last: true
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: body.implicitHeight + 2 * Tokens.padding.medium
                    border.width: activeFocus ? 3 : chosen ? 2 : 0
                    border.color: Colours.palette.m3primary
                    color: chosen ? Colours.tPalette.m3primaryContainer : Colours.tPalette.m3surfaceContainer
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: modelData.label
                    Accessible.checked: chosen
                    Accessible.onPressAction: root.apply(modelData)
                    activeFocusOnTab: true
                    Keys.onReturnPressed: root.apply(modelData)
                    Keys.onEnterPressed: root.apply(modelData)
                    Keys.onSpacePressed: root.apply(modelData)
                    StateLayer {
                        disabled: !!root.pending
                        onClicked: root.apply(swatch.modelData)
                    }
                    ColumnLayout {
                        id: body
                        anchors.fill: parent
                        anchors.margins: Tokens.padding.medium
                        spacing: Tokens.spacing.small
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: Tokens.spacing.extraSmall
                            Repeater {
                                model: swatch.modelData.tones
                                StyledRect {
                                    required property string modelData
                                    Layout.fillWidth: true
                                    implicitHeight: Tokens.padding.extraLarge
                                    radius: Tokens.rounding.small
                                    color: "#" + modelData
                                }
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            StyledText {
                                Layout.fillWidth: true
                                text: swatch.modelData.label
                                color: swatch.chosen ? Colours.palette.m3onPrimaryContainer : Colours.palette.m3onSurface
                                font: Tokens.font.label.medium
                                elide: Text.ElideRight
                            }
                            MaterialIcon {
                                text: "check_circle"
                                visible: swatch.chosen
                                fontStyle: Tokens.font.icon.small
                                color: Colours.palette.m3primary
                                fill: 1
                            }
                        }
                    }
                }
            }
        }

        SectionHeader { text: Tr.tr("Transparency") }
        ToggleRow {
            first: true
            last: !checked
            text: Tr.tr("Transparency")
            subtext: "Ajusta por separado la opacidad del fondo y de las tarjetas"
            checked: GlobalConfig.appearance.transparency.enabled
            onToggled: GlobalConfig.appearance.transparency.enabled = checked
        }
        StepperRow {
            visible: GlobalConfig.appearance.transparency.enabled
            label: "Opacidad del fondo (%)"
            subtext: Colours.light ? "El modo claro resta 10 puntos" : ""
            from: 30
            to: 100
            stepSize: 5
            value: Math.round(GlobalConfig.appearance.transparency.base * 100)
            onMoved: v => GlobalConfig.appearance.transparency.base = v / 100
        }
        StepperRow {
            visible: GlobalConfig.appearance.transparency.enabled
            last: true
            label: "Opacidad de las tarjetas (%)"
            from: 0
            to: 100
            stepSize: 5
            value: Math.round(GlobalConfig.appearance.transparency.layers * 100)
            onMoved: v => GlobalConfig.appearance.transparency.layers = v / 100
        }
    }
}
