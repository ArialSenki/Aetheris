import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.services
import qs.modules.nexus
import qs.modules.nexus.navpane

ColumnLayout {
    id: root

    required property NexusState nState
    readonly property real searchBottom: searchField.y + searchField.height

    spacing: Tokens.spacing.large

    Shortcut {
        sequence: "Ctrl+F"
        enabled: root.visible
        onActivated: { searchField.forceActiveFocus(); searchField.selectAll(); }
    }

    Shortcut {
        sequence: "Alt+Home"
        enabled: root.visible
        onActivated: locations.choose(5)
    }

    Shortcut {
        sequence: "Alt+Left"
        enabled: root.visible && root.nState.canBack
        onActivated: root.nState.back()
    }

    Shortcut {
        sequence: "Alt+Right"
        enabled: root.visible && root.nState.canForward
        onActivated: root.nState.forward()
    }

    Shortcut {
        sequence: "Ctrl+PgDown"
        enabled: root.visible
        onActivated: locations.navigate(1)
    }
    Shortcut {
        sequence: "Ctrl+PgUp"
        enabled: root.visible
        onActivated: locations.navigate(-1)
    }

    SearchBar {
        id: searchField

        Layout.fillWidth: true

        Accessible.name: "Buscar ajustes"
        placeholderText: "Buscar ajustes"
        topPadding: Tokens.padding.medium
        bottomPadding: Tokens.padding.medium

        StyledRect {
            anchors.right: parent.right
            anchors.rightMargin: Tokens.padding.medium
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: hint.implicitWidth + Tokens.padding.small * 2
            implicitHeight: hint.implicitHeight + Tokens.padding.extraSmall * 2
            radius: Tokens.rounding.small
            color: Colours.tPalette.m3surfaceContainerHigh
            opacity: !searchField.activeFocus && !searchField.text && searchField.width >= 275 ? 1 : 0
            Behavior on opacity { Anim { type: Anim.FastEffects } }

            StyledText {
                id: hint
                anchors.centerIn: parent
                text: "Ctrl + F"
                font: Tokens.font.label.small
                color: Colours.palette.m3onSurfaceVariant
            }
        }
        onActiveFocusChanged: if (activeFocus && !text.trim()) locations.cursor = Math.max(0, locations.results.indexOf(root.nState.currentPageIdx))
        onAccepted: locations.accept()
        Keys.onEscapePressed: { clear(); focus = false; }
        Keys.onDownPressed: locations.move(1)
        Keys.onUpPressed: locations.move(-1)
        font: Tokens.font.body.large

        bg.color: Colours.tPalette.m3surfaceContainerLowest
        bg.border.width: 1
        bg.border.color: activeFocus ? Colours.palette.m3primary : Colours.palette.m3outlineVariant
        searchIcon.fontStyle: Tokens.font.icon.medium
        searchIcon.anchors.leftMargin: Tokens.padding.largeIncreased
        clearIcon.font: Tokens.font.icon.medium
        clearIcon.padding: Tokens.padding.extraSmall

        Behavior on bg.border.color {
            CAnim {}
        }

        Binding {
            target: root.nState
            property: "searchOpen"
            value: searchField.text.length > 0
        }
    }

    NavLocations {
        id: locations
        query: searchField.text
        keyboardFocus: searchField.activeFocus
        onChosen: { searchField.clear(); searchField.focus = false; }
        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.topMargin: -topMargin
        Layout.bottomMargin: -bottomMargin
        nState: root.nState
    }
}
