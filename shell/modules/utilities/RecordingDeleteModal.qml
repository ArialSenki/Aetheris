pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Caelestia
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.components.effects
import qs.services

Loader {
    id: root

    required property var props
    required property matrix4x4 deformMatrix

    readonly property string targetPath: props.recordingConfirmDelete
    property string displayedPath
    property bool deletionFailed
    onTargetPathChanged: {
        if (targetPath) {
            displayedPath = targetPath;
            deletionFailed = false;
        }
    }

    function confirm(path: string): void {
        if (!enabled || !visible || opacity < 1 || !path || path !== targetPath || deletionFailed || !path.startsWith("/"))
            return;
        const url = "file://" + path.split("/").map(part => encodeURIComponent(part)).join("/");
        if (CUtils.deleteFile(url))
            props.recordingConfirmDelete = "";
        else
            deletionFailed = true;
    }

    asynchronous: true
    anchors.fill: parent

    opacity: root.props.recordingConfirmDelete ? 1 : 0
    active: !!targetPath || opacity > 0

    sourceComponent: MouseArea {
        id: deleteConfirmation

        enabled: !!root.targetPath
        focus: enabled
        Accessible.role: Accessible.Dialog
        Accessible.name: Tr.tr("Delete recording?")
        Keys.onEscapePressed: root.props.recordingConfirmDelete = ""

        hoverEnabled: true
        onClicked: root.props.recordingConfirmDelete = ""

        Item {
            anchors.fill: parent
            anchors.margins: -Tokens.padding.large
            anchors.rightMargin: -Tokens.padding.large - Config.border.thickness
            anchors.bottomMargin: -Tokens.padding.large - Config.border.thickness
            opacity: 0.5

            StyledRect {
                anchors.fill: parent
                anchors.rightMargin: -parent.width * (1 - root.deformMatrix.m11) / 2 // Additional bit to account for deform
                anchors.bottomMargin: -parent.height * 0.1 // Additional bit to account for overshoot
                topLeftRadius: Tokens.rounding.extraLarge
                color: Colours.palette.m3scrim
            }

            Shape {
                id: shape

                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                asynchronous: true

                // Bottom left
                ShapePath {
                    startX: -root.Config.border.smoothing * 2
                    startY: shape.height - root.Config.border.thickness
                    strokeWidth: 0
                    fillGradient: LinearGradient {
                        orientation: LinearGradient.Horizontal
                        x1: -root.Config.border.smoothing * 2

                        GradientStop {
                            position: 0
                            color: Qt.alpha(Colours.palette.m3scrim, 0)
                        }
                        GradientStop {
                            position: 1
                            color: Colours.palette.m3scrim
                        }
                    }

                    PathLine {
                        relativeX: root.Config.border.smoothing
                        relativeY: 0
                    }
                    PathCubic {
                        relativeX: root.Config.border.smoothing
                        relativeY: -root.Config.border.smoothing
                        relativeControl1X: root.Config.border.smoothing * 0.93
                        relativeControl1Y: -root.Config.border.smoothing * 0.07
                        relativeControl2X: root.Config.border.smoothing * 0.93
                        relativeControl2Y: -root.Config.border.smoothing * 0.07
                    }
                    PathLine {
                        relativeX: 0
                        relativeY: root.Config.border.smoothing + root.Config.border.thickness
                    }
                    PathLine {
                        relativeX: -root.Config.border.smoothing * 2
                        relativeY: 0
                    }
                }

                // Top right curve
                ShapePath {
                    startX: shape.width - root.Config.border.smoothing - root.Config.border.thickness + (1 - root.deformMatrix.m11) * shape.width / 2
                    strokeWidth: 0
                    fillGradient: LinearGradient {
                        orientation: LinearGradient.Vertical
                        y1: -root.Config.border.smoothing * 2

                        GradientStop {
                            position: 0
                            color: Qt.alpha(Colours.palette.m3scrim, 0)
                        }
                        GradientStop {
                            position: 1
                            color: Colours.palette.m3scrim
                        }
                    }

                    PathCubic {
                        relativeX: root.Config.border.smoothing
                        relativeY: -root.Config.border.smoothing
                        relativeControl1X: root.Config.border.smoothing * 0.93
                        relativeControl1Y: -root.Config.border.smoothing * 0.07
                        relativeControl2X: root.Config.border.smoothing * 0.93
                        relativeControl2Y: -root.Config.border.smoothing * 0.07
                    }
                    PathLine {
                        relativeX: 0
                        relativeY: -root.Config.border.smoothing
                    }
                    PathLine {
                        relativeX: root.Config.border.thickness
                        relativeY: 0
                    }
                    PathLine {
                        relativeX: 0
                    }
                }
            }
        }

        StyledRect {
            anchors.centerIn: parent
            radius: Tokens.rounding.extraLarge
            color: Colours.palette.m3surfaceContainerHigh

            scale: root.targetPath || Motion.reduced ? 1 : 0.94

            width: Math.max(0, Math.min(parent.width - Tokens.padding.extraLargeIncreased, implicitWidth))
            implicitWidth: deleteConfirmationLayout.implicitWidth + Tokens.padding.extraExtraLarge
            implicitHeight: deleteConfirmationLayout.implicitHeight + Tokens.padding.extraExtraLarge

            MouseArea {
                anchors.fill: parent
            }

            Elevation {
                anchors.fill: parent
                radius: parent.radius
                z: -1
                level: 3
            }

            ColumnLayout {
                id: deleteConfirmationLayout

                anchors.fill: parent
                anchors.margins: Tokens.padding.large * 1.5
                spacing: Tokens.spacing.medium

                RowLayout {
                    Layout.fillWidth: true
                    MaterialIcon {
                        text: "delete_forever"
                        color: Colours.palette.m3error
                    }
                    StyledText {
                        Layout.fillWidth: true
                        text: Tr.tr("Delete recording?")
                        font: Tokens.font.title.medium
                        wrapMode: Text.Wrap
                    }
                }

                StyledText {
                    Layout.fillWidth: true
                    textFormat: Text.PlainText
                    text: root.deletionFailed ? "No se pudo eliminar la grabación. Comprueba que aún existe y que tienes permiso." : Tr.tr("Recording '%1' will be permanently deleted.").arg(root.displayedPath.split("/").pop())
                    color: Colours.palette.m3onSurfaceVariant
                    font: Tokens.font.body.small
                    wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                    maximumLineCount: 3
                    elide: Text.ElideMiddle
                }

                RowLayout {
                    Layout.topMargin: Tokens.spacing.medium
                    Layout.alignment: Qt.AlignRight
                    spacing: Tokens.spacing.medium

                    TextButton {
                        text: Tr.trCtx("Cancel", "button")
                        type: TextButton.Text
                        Accessible.role: Accessible.Button
                        Accessible.name: text
                        Accessible.onPressAction: if (enabled) clicked()
                        activeFocusOnTab: true
                        focus: true
                        stateLayer.manualHoverOverride: activeFocus
                        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) clicked(); }
                        Keys.onSpacePressed: event => { if (!event.isAutoRepeat) clicked(); }
                        onClicked: root.props.recordingConfirmDelete = ""
                    }

                    TextButton {
                        text: Tr.trCtx("Delete", "button")
                        type: TextButton.Filled
                        inactiveColour: Colours.palette.m3errorContainer
                        inactiveOnColour: Colours.palette.m3onErrorContainer
                        disabled: !root.targetPath || root.deletionFailed || root.opacity < 1
                        Accessible.role: Accessible.Button
                        Accessible.name: text
                        Accessible.onPressAction: if (enabled && !disabled) clicked()
                        activeFocusOnTab: !disabled || activeFocus
                        stateLayer.manualHoverOverride: activeFocus
                        Keys.onSpacePressed: event => { if (!disabled && !event.isAutoRepeat) clicked(); }
                        onClicked: root.confirm(root.displayedPath)
                    }
                }
            }

            Behavior on scale {
                Anim {}
            }
        }
    }

    Behavior on opacity {
        Anim {
            type: Anim.DefaultEffects
        }
    }
}
