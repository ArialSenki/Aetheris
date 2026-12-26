//@ pragma Env QML_IMPORT_PATH=@AETHERIS@/lib/qt6/qml
import Castellano 1.0
import QtQuick
import Quickshell
import Caelestia.I18n
import qs.modules.nexus
ShellRoot {
    property Component inactive: Component { ShellCheck {} }
    Timer { running: true; interval: 150; onTriggered: {
        const pages = PageRegistry.pages.map(p => p.label)
        const valid = (pages.length === 14 || (pages.length === 15 && pages[14] === "Ventanas")) && PageCompRegistry.pageComps.length === pages.length
            && pages[12] === "Actualizaciones" && pages[13] === "Copias de seguridad"
            && pages[4] === "Pantalla" && pages[5] === "Inicio" && pages[6] === "Atajos de teclado"
            && Tr.supportedLanguages.includes("es_ES") && Tr.tr("Network") === "Red"
        console.info(valid ? "CAELESTIA_VALIDADA" : "REVISAR_PAGINAS",JSON.stringify(pages))
        Qt.quit()
    } }
}
