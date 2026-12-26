pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.components
import qs.services
import qs.modules.bar.popouts // Need to import this module so the Wrapper type is the same as others

Item {
    id: root

    required property ShellScreen screen
    required property real borderThickness

    readonly property alias content: content
    readonly property bool centered: content.isDetached || (!content.hasCurrent && (content.nexus.active || content.winfo.active))
    readonly property bool fadingOut: Motion.reduced && content.content.active || centered
    property real offsetScale: content.isDetached || content.hasCurrent || fadingOut ? 0 : 1

    visible: content.hasCurrent || content.isDetached || fadingOut || offsetScale < 1
    clip: true

    implicitWidth: Math.max(0, content.implicitWidth * (1 - offsetScale))
    implicitHeight: Math.max(0, content.implicitHeight)

    x: centered ? Math.max(0, (parent.width - content.nonAnimWidth) / 2)
                          : content.onRight ? Math.max(0, parent.width - width) : 0
    y: {
        if (centered)
            return Math.max(0, (parent.height - content.nonAnimHeight) / 2);

        const off = content.currentCenter - borderThickness - content.nonAnimHeight / 2;
        return Math.max(0, Math.min(off, parent.height - content.nonAnimHeight));
    }

    Behavior on offsetScale {
        enabled: !Motion.reduced
        NumberAnimation {
            duration: Motion.ms(content.hasCurrent ? 160 : 100)
            easing.type: Easing.OutCubic
        }
    }

    Behavior on x {
        enabled: !Motion.reduced && content.isDetached
        Anim {
            duration: content.animLength
            easing: content.animCurve
        }
    }

    Behavior on y {
        enabled: !Motion.reduced && root.offsetScale < 1

        Anim {
            duration: content.animLength
            easing: content.animCurve
        }
    }

    Wrapper {
        id: content

        screen: root.screen
        offsetScale: root.offsetScale

        anchors.verticalCenter: parent.verticalCenter
        readonly property real slideOffset: (implicitWidth + 5) * root.offsetScale
        x: onRight && !root.centered ? root.width - implicitWidth + slideOffset : -slideOffset
    }
}
