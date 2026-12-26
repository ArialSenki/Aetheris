import QtQuick
import QtQuick.Layouts
import Quickshell
import Caelestia
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.services

Item {
    id: root

    required property var list
    readonly property string math: list.displayText.slice((GlobalConfig.launcher.actionPrefix + "calc ").length).trim()
    property string submitted
    readonly property bool active: enabled && list.enabled && list.screenState?.launcher
    readonly property bool ready: active && !!math && math === submitted && !Qalculator.busy
    readonly property bool canCopy: ready && !!Qalculator.rawResult && Qalculator.result.endsWith(" = " + Qalculator.rawResult)

    Accessible.role: Accessible.Button
    Accessible.name: canCopy ? "Copiar resultado" : "Calculadora"
    Accessible.description: result.text
    Accessible.onPressAction: root.onClicked()

    function onClicked(): void {
        if (!canCopy)
            return;
        Quickshell.execDetached(["wl-copy", "--", Qalculator.rawResult]);
        root.list.screenState.launcher = false;
    }

    function schedule(): void {
        submitted = "";
        evaluate.stop();
        if (active && math)
            evaluate.start();
    }

    onMathChanged: schedule()
    onActiveChanged: schedule()
    Component.onCompleted: schedule()

    Timer {
        id: evaluate
        interval: 65
        onTriggered: {
            if (root.active && root.math) {
                Qalculator.evalAsync(root.math);
                root.submitted = root.math;
            }
        }
    }

    implicitHeight: Tokens.sizes.launcher.itemHeight

    anchors.left: parent?.left
    anchors.right: parent?.right

    StateLayer {
        radius: Tokens.rounding.large
        disabled: !root.canCopy
        onClicked: root.onClicked()
    }

    RowLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.margins: Tokens.padding.medium

        spacing: Tokens.spacing.medium

        MaterialIcon {
            text: "function"
            fontStyle: Tokens.font.icon.extraLarge
            Layout.alignment: Qt.AlignVCenter
        }

        StyledText {
            id: result

            color: root.ready && !root.canCopy ? Colours.palette.m3error
                : root.math ? Colours.palette.m3onSurface : Colours.palette.m3onSurfaceVariant
            textFormat: Text.PlainText
            text: root.math ? (root.ready ? Tr.trMarked(Qalculator.result) : Tr.tr("Calculating...")) : Tr.tr("Type an expression to calculate")
            elide: Text.ElideLeft

            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
        }

        StyledRect {
            color: Colours.palette.m3tertiary
            radius: Tokens.rounding.large
            clip: true

            implicitWidth: (stateLayer.containsMouse ? label.implicitWidth + label.anchors.rightMargin : 0) + icon.implicitWidth + Tokens.padding.medium * 2
            implicitHeight: Math.max(label.implicitHeight, icon.implicitHeight) + Tokens.padding.small

            Layout.alignment: Qt.AlignVCenter

            StateLayer {
                id: stateLayer

                Accessible.role: Accessible.Button
                Accessible.name: label.text
                Accessible.onPressAction: clicked(null)
                onClicked: {
                    if (!root.active || !GlobalConfig.general.apps.terminal.length)
                        return;
                    const expression = root.math;
                    Quickshell.execDetached([...GlobalConfig.general.apps.terminal, "qalc", "-i", ...(expression ? [" " + expression] : [])]);
                    root.list.screenState.launcher = false;
                }

                color: Colours.palette.m3onTertiary
            }

            StyledText {
                id: label

                anchors.verticalCenter: parent.verticalCenter
                anchors.right: icon.left
                anchors.rightMargin: Tokens.spacing.small

                text: Tr.tr("Open in calculator")
                color: Colours.palette.m3onTertiary
                font: Tokens.font.label.medium

                opacity: stateLayer.containsMouse ? 1 : 0

                Behavior on opacity {
                    Anim {
                        type: Anim.DefaultEffects
                    }
                }
            }

            MaterialIcon {
                id: icon

                anchors.verticalCenter: parent.verticalCenter
                anchors.right: parent.right
                anchors.rightMargin: Tokens.padding.medium

                text: "open_in_new"
                color: Colours.palette.m3onTertiary
                fontStyle: Tokens.font.icon.large
            }

            Behavior on implicitWidth {
                Anim {
                    type: Anim.Emphasized
                }
            }
        }
    }
}
