pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Caelestia.Config
import qs.components
import qs.components.containers
import qs.components.effects
import qs.services

Item {
    id: root

    required property NotifData notif

    Layout.fillWidth: true
    implicitHeight: flickable.contentHeight

    layer.enabled: flickable.contentWidth > width
    layer.smooth: true
    layer.effect: Mask {
        maskSource: gradientMask
    }

    Item {
        id: gradientMask

        anchors.fill: parent
        layer.enabled: root.layer.enabled
        visible: false

        Rectangle {
            anchors.fill: parent

            gradient: Gradient {
                orientation: Gradient.Horizontal

                GradientStop {
                    position: 0
                    color: Qt.rgba(0, 0, 0, 0)
                }
                GradientStop {
                    position: 0.1
                    color: Qt.rgba(0, 0, 0, 1)
                }
                GradientStop {
                    position: 0.9
                    color: Qt.rgba(0, 0, 0, 1)
                }
                GradientStop {
                    position: 1
                    color: Qt.rgba(0, 0, 0, 0)
                }
            }
        }

        Rectangle {
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.left: parent.left

            implicitWidth: parent.width / 2
            opacity: flickable.contentX > 0 ? 0 : 1

            Behavior on opacity {
                Anim {
                    type: Anim.DefaultEffects
                }
            }
        }

        Rectangle {
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.right: parent.right

            implicitWidth: parent.width / 2
            opacity: flickable.contentX < flickable.contentWidth - parent.width ? 0 : 1

            Behavior on opacity {
                Anim {
                    type: Anim.DefaultEffects
                }
            }
        }
    }

    StyledFlickable {
        id: flickable

        anchors.fill: parent
        clip: true
        contentWidth: Math.max(width, actionList.implicitWidth)
        contentHeight: actionList.implicitHeight
        flickableDirection: Flickable.HorizontalFlick

        RowLayout {
            id: actionList

            anchors.fill: parent
            spacing: Tokens.spacing.small

            Repeater {
                model: [
                    {
                        isClose: true
                    },
                    ...(root.notif?.actions ?? []).filter(a => typeof a?.invoke === "function"),
                    {
                        isCopy: true
                    }
                ]

                StyledRect {
                    id: action

                    required property var modelData

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    implicitWidth: actionInner.implicitWidth + Tokens.padding.medium * 2
                    implicitHeight: actionInner.implicitHeight + Tokens.padding.small

                    Layout.preferredWidth: implicitWidth
                    radius: actionStateLayer.pressed ? Tokens.rounding.medium / 2 : Tokens.rounding.medium
                    color: Colours.layer(Colours.palette.m3surfaceContainerHighest, 4)

                    Timer {
                        id: copyTimer

                        interval: 3000
                    }

                    StateLayer {
                        id: actionStateLayer

                        disabled: !root.notif || root.notif.closed || (!!action.modelData.isCopy && !root.notif.body && !root.notif.summary)
                        activeFocusOnTab: enabled
                        manualHoverOverride: activeFocus
                        onActiveFocusChanged: {
                            if (!activeFocus) return;
                            if (action.x < flickable.contentX)
                                flickable.contentX = action.x;
                            else if (action.x + action.width > flickable.contentX + flickable.width)
                                flickable.contentX = action.x + action.width - flickable.width;
                        }
                        Accessible.role: Accessible.Button
                        Accessible.onPressAction: if (enabled) clicked(null)
                        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) clicked(null); }
                        Keys.onSpacePressed: event => { if (!event.isAutoRepeat) clicked(null); }
                        Accessible.name: action.modelData.isClose ? "Cerrar notificación" : action.modelData.isCopy ? "Copiar texto" : action.modelData.text
                        onClicked: {
                            if (!enabled) return;
                            if (action.modelData.isClose) {
                                root.notif.close();
                            } else if (action.modelData.isCopy) {
                                Quickshell.clipboardText = root.notif.body || root.notif.summary;
                                copyTimer.restart();
                            } else if (action.modelData.invoke) {
                                action.modelData.invoke();
                            }
                        }
                    }

                    Loader {
                        id: actionInner

                        anchors.centerIn: parent
                        sourceComponent: action.modelData.isClose || action.modelData.isCopy ? iconBtn : root.notif?.hasActionIcons ? iconComp : textComp
                    }

                    Component {
                        id: iconBtn

                        MaterialIcon {
                            animate: action.modelData.isCopy ?? false
                            text: action.modelData.isCopy ? (copyTimer.running ? "inventory" : "content_copy") : "close"
                            color: Colours.palette.m3onSurfaceVariant
                        }
                    }

                    Component {
                        id: iconComp

                        IconImage {
                            asynchronous: true
                            source: Quickshell.iconPath(action.modelData.identifier)
                        }
                    }

                    Component {
                        id: textComp

                        StyledText {
                            width: Math.min(implicitWidth, Math.max(0, root.width - root.Tokens.padding.medium * 2))
                            elide: Text.ElideRight
                            text: action.modelData.text
                            color: Colours.palette.m3onSurfaceVariant
                        }
                    }

                    Behavior on radius {
                        enabled: !Motion.reduced
                        Anim {
                            type: Anim.FastSpatial
                        }
                    }
                }
            }
        }
    }
}
