pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Pipewire
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.components.controls
import qs.modules.nexus
import qs.services
import qs.utils
import qs.modules.nexus.common

PageBase {
    id: root

    title: "Mezclador"
    isSubPage: true
    summary: "Volumen por aplicación"
    readonly property string query: PageRegistry.clean(search.text).trim()

    ColumnLayout {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth
        spacing: Tokens.spacing.extraSmall / 2

        SearchBar {
            id: search
            visible: Audio.streams.length > 3 || text.length || activeFocus
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.bottomMargin: Tokens.spacing.medium
            placeholderText: width > 280 ? "Buscar aplicaciones" : "Buscar"
            Accessible.name: "Filtrar aplicaciones de audio"
            Keys.onEscapePressed: event => {
                if (text) clear();
                else event.accepted = false;
            }
        }

        ItemList {
            id: streamList

            first: true
            last: true
            showList: true
            placeholderIcon: "music_off"
            placeholderText: root.query ? "Sin coincidencias" : "Sin audio activo"
            color: list.count === 0 ? Colours.tPalette.m3surfaceContainer : "transparent"
            list.spacing: Tokens.spacing.extraSmall / 2

            model: ScriptModel {
                values: Audio.streams.filter(node => !root.query || PageRegistry.clean(Audio.getStreamName(node)).includes(root.query))
            }

            delegate: SliderRow {
                id: stream

                required property PwNode modelData
                required property int index

                anchors.left: streamList.list.contentItem.left
                anchors.right: streamList.list.contentItem.right
                first: index === 0
                last: index === streamList.list.count - 1

                icon: Icons.getVolumeIcon(stream.modelData?.audio?.volume ?? 0, stream.modelData?.audio?.muted ?? false)
                label: Audio.getStreamName(stream.modelData)
                valueLabel: muted ? "Silenciado" : Strings.percentOne(value)
                value: stream.modelData?.audio?.volume ?? 0
                enabled: !!stream.modelData?.ready && !!stream.modelData?.audio
                canMute: true
                muted: !!stream.modelData?.audio?.muted
                onMuteRequested: mute => Audio.setStreamMuted(stream.modelData, mute)
                onMoved: v => Audio.setStreamVolume(stream.modelData, v)
            }
        }
    }
}
