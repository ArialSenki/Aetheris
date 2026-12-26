pragma ComponentBehavior: Bound

import QtQuick
import qs.services

// The active panel owns input immediately. Reversing direction reuses the
// existing item and starts from its current opacity, without a delayed unload.
Loader {
    id: root

    required property bool shouldBeActive
    property bool slide: false
    property bool onRight: false
    readonly property bool instant: Motion.transition === "none"
    property real reveal: shouldBeActive ? 1 : 0

    active: shouldBeActive || reveal > 0
    enabled: shouldBeActive
    visible: active
    opacity: reveal
    z: shouldBeActive ? 1 : 0

    transform: Translate {
        x: root.slide ? Motion.distance(root.onRight ? 9 : -9) * (1 - root.reveal) : 0
    }

    Behavior on reveal {
        enabled: !root.instant
        NumberAnimation {
            duration: Motion.ms(root.shouldBeActive ? 150 : 90)
            easing.type: Easing.OutCubic
        }
    }
}
