pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.modules.nexus
import qs.components
import qs.services

DialogRowButton {
    id: root
    required property string detail
    openHeight: Math.min(rootParent.height * 0.9, Math.max(270, Tokens.padding.extraLarge * 8 + 75))
    acceptAllowed: !Maintenance.busy && !Maintenance.data.locked
    content: StyledText {
        text: root.detail
        color: Colours.palette.m3onSurfaceVariant
        font: Tokens.font.body.medium
        verticalAlignment: Text.AlignVCenter
        wrapMode: Text.WordWrap
    }
}
