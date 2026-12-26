pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import Caelestia
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.utils

Item {
    id: root

    required property Brightness.Monitor monitor
    required property ScreenState screenState

    required property real volume
    required property bool muted
    required property real sourceVolume
    required property bool sourceMuted
    required property real brightness

    readonly property bool interacting: output.dragging || !!(microphone.item as Level)?.dragging || !!(display.item as Level)?.dragging
    readonly property real columnWidth: Math.max(Tokens.sizes.osd.sliderWidth + Tokens.padding.large * 2, 88, Math.ceil(longestLabel.width) + Tokens.padding.medium)
    TextMetrics {
        id: longestLabel
        font: Tokens.font.label.medium
        text: "Micrófono"
    }
    implicitWidth: layout.implicitWidth + Tokens.padding.large + layout.anchors.horizontalCenterOffset * 2
    implicitHeight: layout.implicitHeight + Tokens.padding.large * 2

    RowLayout {
        id: layout

        anchors.centerIn: parent
        anchors.horizontalCenterOffset: CUtils.clamp(Tokens.padding.large - Config.border.thickness, 0, Tokens.padding.large) / 2
        spacing: Tokens.spacing.small

        Level {
            id: output
            title: "Volumen"
            canMute: true
            onMuteRequested: {
                const sink = Audio.sink;
                if (sink?.ready && sink.audio) sink.audio.muted = !sink.audio.muted;
            }
            available: !!Audio.sink?.audio
            muted: root.muted
            icon: Icons.getVolumeIcon(root.volume, muted)
            level: root.volume
            maximum: GlobalConfig.services.maxVolume
            onAdjusted: value => Audio.setVolume(value)
            onStepped: up => up ? Audio.incrementVolume() : Audio.decrementVolume()
        }

        WrappedLoader {
            id: microphone
            shouldBeActive: !!Audio.source?.audio && Config.osd.enableMicrophone && (!Config.osd.enableBrightness || !root.monitor || !root.screenState?.session)

            sourceComponent: Level {
                title: "Micrófono"
                canMute: true
                onMuteRequested: {
                    const source = Audio.source;
                    if (source?.ready && source.audio) source.audio.muted = !source.audio.muted;
                }
                available: !!Audio.source?.audio
                muted: root.sourceMuted
                icon: Icons.getMicVolumeIcon(root.sourceVolume, muted)
                level: root.sourceVolume
                maximum: GlobalConfig.services.maxVolume
                onAdjusted: value => Audio.setSourceVolume(value)
                onStepped: up => up ? Audio.incrementSourceVolume() : Audio.decrementSourceVolume()
            }
        }

        WrappedLoader {
            id: display
            shouldBeActive: Config.osd.enableBrightness && !!root.monitor

            sourceComponent: Level {
                title: "Brillo"
                available: !!root.monitor
                icon: `brightness_${Math.round(level * 6) + 1}`
                level: root.brightness
                onAdjusted: value => root.monitor?.setBrightness(value)
                onStepped: up => {
                    const monitor = root.monitor;
                    if (monitor)
                        monitor.setBrightness(monitor.brightness + (up ? 1 : -1) * GlobalConfig.services.brightnessIncrement);
                }
            }
        }
    }

    component Level: CustomMouseArea {
        id: control

        required property string title
        required property string icon
        required property real level
        required property bool available
        property real maximum: 1
        property bool muted: false
        property bool canMute: false
        readonly property bool dragging: slider.pressed
        signal muteRequested
        signal adjusted(real value)
        signal stepped(bool up)

        function onWheel(event: WheelEvent): void {
            if (available && event.angleDelta.y)
                stepped(event.angleDelta.y > 0);
        }

        readonly property bool emphasized: available && (hover.hovered || slider.pressed || slider.activeFocus)
        HoverHandler { id: hover }

        implicitWidth: root.columnWidth
        implicitHeight: stack.implicitHeight + Tokens.padding.medium * 2

        StyledRect {
            anchors.fill: parent
            color: control.emphasized ? Colours.tPalette.m3surfaceContainerHigh : Colours.tPalette.m3surfaceContainer
            border.width: 1
            border.color: Qt.alpha(control.muted ? Colours.palette.m3error : Colours.palette.m3primary,
                control.emphasized ? 0.6 : control.available && control.muted ? 0.25 : 0)
            radius: Tokens.rounding.large
            Behavior on border.color { CAnim {} }
        }

        Column {
            id: stack
            anchors.centerIn: parent
            width: parent.width
            spacing: Tokens.spacing.small

            StyledText {
                width: parent.width
                text: control.title
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.label.medium
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
            }

            FilledSlider {
                id: slider
                anchors.horizontalCenter: parent.horizontalCenter
                width: Tokens.sizes.osd.sliderWidth
                height: Tokens.sizes.osd.sliderHeight
                Accessible.name: control.title
                Accessible.description: !control.available ? "No disponible" :
                    (control.muted ? "Silenciado, " : "") + Math.round(control.level * 100) + " %"
                enabled: control.available
                activeFocusOnTab: enabled
                Keys.onUpPressed: control.stepped(true)
                Keys.onDownPressed: control.stepped(false)
                Keys.onLeftPressed: control.stepped(false)
                Keys.onRightPressed: control.stepped(true)
                Keys.onSpacePressed: event => { if (!event.isAutoRepeat && control.canMute && control.available) control.muteRequested(); }
                opacity: enabled && !control.muted ? 1 : 0.48
                icon: control.icon
                value: control.level
                to: control.maximum
                onMoved: control.adjusted(value)
                Behavior on opacity { enabled: !Motion.instant; Anim { type: Anim.DefaultEffects } }
            }

            StyledRect {
                anchors.horizontalCenter: parent.horizontalCenter
                implicitWidth: Math.max(valueText.implicitWidth + Tokens.padding.medium * 2, parent.width - Tokens.padding.large)
                implicitHeight: valueText.implicitHeight + Tokens.padding.small * 2
                radius: Tokens.rounding.full
                color: !control.available ? "transparent" : control.muted ? Colours.palette.m3errorContainer
                    : control.canMute ? Colours.palette.m3secondaryContainer : Colours.tPalette.m3surfaceContainerHigh

                StyledText {
                    id: valueText
                    anchors.centerIn: parent
                    text: !control.available ? "—" : control.muted && !control.emphasized ? "Silencio" : Math.round(control.level * 100) + " %"
                    color: !control.available ? Colours.palette.m3outline : control.muted ? Colours.palette.m3onErrorContainer
                        : control.canMute ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3primary
                    font: Tokens.font.label.large
                }
                StateLayer {
                    visible: control.canMute
                    disabled: !control.available || !control.canMute
                    color: valueText.color
                    Accessible.role: Accessible.CheckBox
                    Accessible.name: "Silenciar " + control.title.toLowerCase()
                    Accessible.checked: control.muted
                    Accessible.onPressAction: if (enabled) clicked(null)
                    QQC.ToolTip.delay: 350
                    QQC.ToolTip.visible: containsMouse && enabled
                    QQC.ToolTip.text: (control.muted ? "Activar " : "Silenciar ") + control.title.toLowerCase()
                    onClicked: if (enabled) control.muteRequested()
                }
            }
        }
    }

    component WrappedLoader: Loader {
        required property bool shouldBeActive

        asynchronous: true
        Layout.preferredWidth: shouldBeActive ? root.columnWidth : 0
        Layout.minimumWidth: 0
        opacity: shouldBeActive ? 1 : 0
        active: shouldBeActive || opacity > 0 || Layout.preferredWidth > 0
        enabled: shouldBeActive
        visible: active
        clip: width < root.columnWidth

        Behavior on Layout.preferredWidth { enabled: !Motion.reduced; Anim { type: Anim.FastEffects } }
        Behavior on opacity { enabled: !Motion.instant; Anim { type: Anim.DefaultEffects } }
    }
}
