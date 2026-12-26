pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.Services
import qs.components
import qs.components.controls
import qs.services

Item {
    id: root

    required property bool clickable
    signal selected

    anchors.top: parent.top
    anchors.bottom: parent.bottom

    implicitWidth: layout.implicitWidth + layout.anchors.margins * 2

    ServiceRef {
        service: Cpu
    }

    ServiceRef {
        service: Memory
    }

    ServiceRef {
        service: Storage
    }

    ColumnLayout {
        id: layout

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.margins: Tokens.padding.large
        spacing: Tokens.spacing.medium

        Resource {
            icon: "memory"
            label: "Procesador"
            usage: Cpu.percentage
        }

        Resource {
            icon: "memory_alt"
            label: "Memoria"
            usage: Memory.percentage
            fgColour: Colours.palette.m3tertiary
        }

        Resource {
            icon: "hard_disk"
            label: "Almacenamiento"
            usage: Storage.percentage
            fgColour: Colours.palette.m3secondary
        }
    }

    component Resource: CircularProgress {
        id: res

        required property string icon
        required property string label
        required property real usage

        value: isFinite(usage) ? usage : 0

        Layout.fillHeight: true
        implicitSize: height
        strokeWidth: Tokens.sizes.dashboard.resourceProgressThickness

        Behavior on clampedVal {
            Anim {}
        }

        HoverHandler { id: hover }

        StateLayer {
            id: action
            disabled: !root.clickable
            radius: Tokens.rounding.full
            Accessible.role: Accessible.Button
            Accessible.name: res.label + " · " + percentage.text
            Accessible.onPressAction: if (!disabled) root.selected()
            onClicked: root.selected()
        }

        StyledText {
            id: percentage
            anchors.centerIn: parent
            text: isFinite(res.usage) ? Math.round(res.usage * 100) + "%" : "—"
            font: Tokens.font.label.medium
            color: res.fgColour
            opacity: hover.hovered || action.activeFocus ? 1 : 0
            Behavior on opacity { Anim { type: Anim.FastEffects } }
        }

        MaterialIcon {
            anchors.centerIn: parent
            opacity: 1 - percentage.opacity
            text: res.icon
            font: Tokens.font.icon.large
            color: res.fgColour
        }
    }
}
