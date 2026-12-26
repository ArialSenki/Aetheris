import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.modules.nexus
import qs.components
import qs.services

StyledText {
    Layout.fillWidth: true
    Layout.margins: Tokens.padding.small
    visible: !!text
    textFormat: Text.PlainText
    text: Maintenance.failed ? Maintenance.message : Maintenance.busy ? ({
            "consulta-aur": "Comparando versiones publicadas en AUR…",
            "consulta": "Consultando los repositorios…",
            "verificar": "Comprobando la interfaz…",
            "guardar": "Creando la copia…",
            "revisar": "Revisando la integración…",
            "integridad": "Verificando archivos…",
            "preferencias": "Recuperando preferencias…",
            "restaurar": "Guardando el estado actual y restaurando…"
        })[Maintenance.action] || "" : Maintenance.message
    color: Maintenance.failed ? Colours.palette.m3error : Colours.palette.m3primary
    font: Tokens.font.body.small
    wrapMode: Text.WordWrap
}
