pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import QtQuick.Dialogs as Native
import Caelestia.Config
import qs.components
import qs.components.filedialog
import qs.modules.nexus as Settings
import qs.services
import qs.utils

StyledRect {
    id: root

    required property Item desktop
    required property Item area
    property point origin
    property string targetId
    property string section
    readonly property var preferences: desktop.preferences
    readonly property var labels: ({clock:"Reloj",calendar:"Calendario",performance:"Rendimiento",media:"Multimedia"})
    readonly property var symbols: ({clock:"schedule",calendar:"calendar_month",performance:"monitoring",media:"music_note"})
    readonly property bool opened: desktop.menuOpen
    readonly property var target: preferences.shortcuts.find(link => DesktopSettings.shortcutKey(link.type,link.value) === targetId)
    readonly property var actions: {
        if (!opened && !visible) return [];
        const list = [];
        if (section === "widgets") {
            for (const id of DesktopSettings.widgets)
                list.push({key:id,label:labels[id],icon:symbols[id],checked:preferences[id]});
            list.push({key:"reset",label:"Restablecer posiciones",icon:"restart_alt"});
        } else if (section === "icons") {
            list.push({key:"icons",label:"Mostrar accesos",icon:"grid_view",checked:preferences.icons});
            list.push({key:"apps",label:"Aplicaciones",icon:"apps",next:true});
            list.push({key:"folder",label:"Añadir carpeta",icon:"create_new_folder"});
            list.push({key:"file",label:"Añadir archivo",icon:"note_add"});
        } else if (section === "apps") {
            const added = new Set(preferences.shortcuts.filter(s => s.type === "app").map(s => s.value));
            for (const row of StartMenu.visibleApps) {
                const app = row.app;
                if (app) list.push({key:"app",value:app.id,label:app.name,icon:"apps",checked:added.has(app.id)});
            }
        } else {
            if (target || DesktopSettings.widgets.includes(targetId))
                list.push({key:"hide",label:target ? "Quitar acceso directo" : "Ocultar este widget",icon:"remove_circle"});
            list.push({key:"edit",label:desktop.editing ? "Terminar edición" : "Editar escritorio",icon:desktop.editing ? "done" : "open_with"});
            list.push({key:"clean",label:"Modo limpio",icon:"visibility_off",checked:preferences.clean});
            list.push({key:"widgets",label:"Widgets",icon:"widgets",next:true});
            list.push({key:"iconsPage",label:"Accesos directos",icon:"grid_view",next:true});
            list.push({key:"wall",label:"Cambiar fondo aquí",icon:"wallpaper"});
            if (preferences.wallpaper)
                list.push({key:"resetWall",label:"Usar el fondo general",icon:"reset_image"});
            list.push({key:"settings",label:"Personalizar escritorio",icon:"tune"});
        }
        return list;
    }

    function choose(action) {
        const connector = desktop.connector;
        if (!opened || !connector || !action) return;
        const key = action.key;
        if (action.next) {
            section = key === "iconsPage" ? "icons" : key;
            return;
        }
        if (key === "settings") {
            desktop.finish();
            Settings.WindowFactory.create(null, {initialPage:0,initialSubPage:5,screen:desktop.screen});
            return;
        }
        if (!DesktopSettings.writable) return;
        if (key === "edit") DesktopSettings.edit(connector,!desktop.editing);
        else if (key === "reset") DesktopSettings.resetPositions(connector);
        else if (key === "hide") {
            if (target) DesktopSettings.toggleShortcut(connector,target.type,target.value);
            else DesktopSettings.set(connector,targetId,false);
        } else if (key === "wall") wallpaper.open();
        else if (key === "resetWall") DesktopSettings.set(connector,"wallpaper","");
        else if (key === "folder") folder.open();
        else if (key === "file") file.open();
        else if (key === "app") {
            DesktopSettings.toggleShortcut(connector,"app",action.value);
            if (preferences.clean) DesktopSettings.set(connector,"clean",false);
            return;
        } else {
            DesktopSettings.set(connector,key,!action.checked);
            if (key !== "clean" && preferences.clean && !action.checked)
                DesktopSettings.set(connector,"clean",false);
            if (key !== "clean") return;
        }
        desktop.dismiss();
    }

    function addPath(type,value) {
        if (!DesktopSettings.local(value)) return;
        const id = desktop.connector;
        if (!preferences.shortcuts.some(s => s.type === type && s.value === value))
            DesktopSettings.toggleShortcut(id,type,value);
        else DesktopSettings.set(id,"icons",true);
        if (preferences.clean) DesktopSettings.set(id,"clean",false);
    }

    function back(): void {
        if (!section) desktop.dismiss();
        else section = section === "apps" ? "icons" : "";
    }

    objectName: "desktopContext"
    width: Math.min(290, area.width)
    height: Math.min(area.height, Math.max(0, header.height + 24 + Math.min(9, actions.length) * 40 + (warning.visible ? warning.implicitHeight + 8 : 0)))
    x: Math.max(area.x, Math.min(origin.x, area.x + area.width - width))
    y: Math.max(area.y, Math.min(origin.y, area.y + area.height - height))
    radius: Tokens.rounding.extraLarge
    color: Colours.palette.m3surfaceContainerHigh
    border.width: 1
    border.color: Colours.palette.m3outlineVariant
    enabled: opened
    visible: opacity > 0
    opacity: opened ? 1 : 0
    scale: opened ? 1 : 1 - Motion.distance(.035)
    Behavior on opacity {
        enabled: Motion.transition !== "none"
        NumberAnimation { duration: Motion.ms(root.opened ? 130 : 90); easing.type: Easing.OutCubic }
    }
    Behavior on scale {
        enabled: !Motion.reduced
        NumberAnimation { duration: Motion.ms(140); easing.type: Easing.OutCubic }
    }
    onSectionChanged: list.positionViewAtBeginning()
    onOpenedChanged: if (opened) list.positionViewAtBeginning()

    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 0

        Item {
            id: header
            Layout.fillWidth: true
            implicitHeight: 40
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                MaterialIcon {
                    text: root.section ? "arrow_back" : "desktop_windows"
                    color: Colours.palette.m3primary
                    fontStyle: Tokens.font.icon.small
                }
                StyledText {
                    Layout.fillWidth: true
                    text: root.section === "widgets" ? "Widgets" : root.section === "apps" ? "Aplicaciones" :
                        root.section === "icons" ? "Accesos directos" : root.desktop.connector
                    font: Tokens.font.title.small
                    color: Colours.palette.m3primary
                    elide: Text.ElideRight
                }
                MaterialIcon {
                    visible: !root.section
                    text: "close"
                    fontStyle: Tokens.font.icon.small
                }
            }
            StateLayer {
                radius: Tokens.rounding.large
                Accessible.role: Accessible.Button
                Accessible.name: root.section ? "Volver" : "Cerrar menú"
                Accessible.onPressAction: root.back()
                onClicked: root.back()
            }
        }

        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.actions
            currentIndex: -1
            QQC.ScrollBar.vertical: QQC.ScrollBar { policy: QQC.ScrollBar.AsNeeded }
            delegate: Item {
                id: row
                required property var modelData
                objectName: "desktopContext-" + modelData.key
                width: list.width - (list.contentHeight > list.height + 1 ? 7 : 0)
                height: 40
                enabled: modelData.next || modelData.key === "settings" || DesktopSettings.writable
                opacity: enabled ? 1 : .45
                Accessible.name: modelData.label
                Accessible.role: typeof modelData.checked === "boolean" ? Accessible.CheckBox : Accessible.Button
                Accessible.checked: modelData.checked === true
                Accessible.onPressAction: root.choose(modelData)
                StateLayer {
                    radius: Tokens.rounding.large
                    onClicked: root.choose(row.modelData)
                }
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 9
                    anchors.rightMargin: 9
                    spacing: 12
                    MaterialIcon {
                        text: row.modelData.icon
                        color: row.modelData.checked ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                        fontStyle: Tokens.font.icon.small
                    }
                    StyledText {
                        Layout.fillWidth: true
                        textFormat: Text.PlainText
                        text: row.modelData.label
                        font: Tokens.font.body.medium
                        elide: Text.ElideRight
                    }
                    MaterialIcon {
                        visible: row.modelData.next || row.modelData.checked === true
                        text: row.modelData.next ? "chevron_right" : "check"
                        fontStyle: Tokens.font.icon.small
                        color: Colours.palette.m3primary
                    }
                }
            }
        }
        StyledText {
            id: warning
            visible: text.length > 0
            Layout.fillWidth: true
            Layout.topMargin: 8
            font: Tokens.font.body.small
            wrapMode: Text.Wrap
            color: Colours.palette.m3error
            text: DesktopSettings.issue
        }
    }

    FileDialog {
        id: wallpaper
        title: "Fondo de esta pantalla"
        filterLabel: "Imágenes"
        filters: Images.validImageExtensions
        onAccepted: path => DesktopSettings.set(root.desktop.connector,"wallpaper",path)
    }
    FileDialog {
        id: file
        title: "Añadir un archivo al escritorio"
        onAccepted: path => root.addPath("file",path)
    }
    Native.FolderDialog {
        id: folder
        title: "Añadir una carpeta al escritorio"
        onAccepted: root.addPath("folder",Paths.toLocalFile(selectedFolder))
    }
}
