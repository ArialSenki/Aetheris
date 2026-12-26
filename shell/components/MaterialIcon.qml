import QtQuick
import Caelestia.Config
import qs.services

StyledText {
    property real fill
    property int grade: Colours.light ? 0 : -25
    property font fontStyle: Tokens.font.icon.small

    // Center the glyph even when a layout allocates a wider cell. Compensate
    // the font baseline inside the original bounds, without moving hit targets.
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    topPadding: fontStyle.pointSize >= Tokens.font.icon.medium.pointSize ? 1 : 0
    bottomPadding: -topPadding

    font: Tokens.font.icon.size(fontStyle.pointSize).weight(fontStyle.weight).vaxes(fontStyle.variableAxes).fill(fill.toFixed(1)).grade(grade).build()
}
