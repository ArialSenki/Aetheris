pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import qs.services
import qs.utils

Item {
    id: root

    implicitWidth: 128
    implicitHeight: 128
    property color topColour: Colours.palette.m3primary
    property color bottomColour: Colours.palette.m3onSurface
    readonly property bool monogram: SysInfo.logoChoice === "aetheris-a"
    property real reveal: 1
    readonly property real arcProgress: Math.max(0, Math.min(1, (reveal - 0.18) / 0.56))
    readonly property real starProgress: Math.max(0, Math.min(1, (reveal - 0.54) / (1 - 0.54)))

    property bool interactive: false
    property bool activated: false
    readonly property real orbitProgress: mark.phase
    readonly property bool canOrbit: interactive && SysInfo.ether && visible && !Motion.reduced && !Motion.gameReduced && Motion.scale > 0

    function playOrbit(): void {
        if (canOrbit && !orbit.running)
            orbit.start();
    }

    onActivatedChanged: if (activated) playOrbit()
    onCanOrbitChanged: if (!canOrbit && orbit.running) orbit.stop()

    Item {
        visible: SysInfo.ether
        anchors.centerIn: parent
        width: Math.min(root.width, root.height)
        height: width
        opacity: Math.min(1, root.reveal * 1.6)
        scale: 1 - Motion.distance(0.14) * (1 - root.reveal)

        Image {
            anchors.fill: parent
            visible: !mark.active
            source: SysInfo.ether && !mark.active ? Qt.resolvedUrl("../assets/eter.svg") : ""
            sourceSize: Qt.size(256, 256)
            mipmap: true
        }
        Loader {
            id: mark
            anchors.fill: parent
            active: root.interactive && SysInfo.ether
            property real phase: 0
            sourceComponent: EtherMark {
                phase: mark.phase
            }
        }
        NumberAnimation {
            id: orbit
            target: mark
            property: "phase"
            from: 0
            to: 1
            duration: Motion.ms(root.width < 40 ? 1680 : 2400)
            onStopped: mark.phase = 0
        }
    }

    // Same viewBox and paths as assets/logo.svg, with independent theme inks.
    Item {
        visible: !SysInfo.ether
        width: 128
        height: 128
        anchors.centerIn: parent
        scale: Math.min(root.width, root.height) / 128

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            opacity: Math.min(1,root.reveal * 2.5)
            transform: Translate { y: Motion.distance(9) * (1 - Math.min(1,root.reveal * 2.5)) }
            ShapePath {
                strokeColor: "transparent"
                fillColor: root.topColour
                PathSvg {
                    path: root.monogram
                        ? "M 10 103 L 53 18 Q 56 12 63 12 Q 70 12 73 18 L 92 56 Q 84 63 76 65 L 63 37 L 39 86 Q 31 102 17 111 C 11 115 6 111 10 103 Z"
                        : "M 20 81 A 46 46 0 0 1 100 38 Q 92 46 83 50 L 70 32 Q 64 22 58 33 L 34 77 Q 27 80 21 81 Z M 48 71 L 64 44 L 73 57 Q 61 65 48 71 Z M 32 98 A 46 46 0 0 0 109 61 Q 78 82 48 93 Q 38 96 32 98 Z"
                }
            }
        }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            opacity: root.arcProgress
            transform: Translate { x: Motion.distance(-12) * (1 - root.arcProgress) }
            ShapePath {
                strokeColor: "transparent"
                fillColor: root.bottomColour
                PathSvg {
                    path: root.monogram
                        ? "M 33 109 C 47 81 62 81 82 73 Q 94 68 101 60 C 103 58 106 60 105 63 Q 103 72 97 78 L 113 108 Q 116 114 109 114 L 100 114 Q 94 114 91 108 L 81 87 C 65 93 53 92 38 112 Q 30 118 33 109 Z"
                        : "M 14 67 C -8 91 4 104 42 89 C 74 77 103 57 118 39 Q 124 31 122 29 Q 121 28 120 30 C 108 46 69 70 39 82 Q 7 95 14 69 Q 15 66 14 67 Z"
                }
            }
        }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            opacity: root.starProgress
            transform: Scale {
                origin.x: root.monogram ? 105 : 104
                origin.y: root.monogram ? 31 : 20
                xScale: 1 - Motion.distance(0.65) * Math.pow(1 - root.starProgress, 2)
                yScale: xScale
            }
            ShapePath {
                strokeColor: "transparent"
                fillColor: root.topColour
                PathSvg {
                    path: root.monogram
                        ? "M 105 12 C 107 12 107 28 121 30 Q 125 31 121 33 C 108 36 107 51 105 51 C 103 51 102 36 89 33 Q 85 31 89 30 C 103 28 103 12 105 12 Z"
                        : "M 104 3 C 106 3 106 17 117 19 Q 121 20 117 22 C 106 24 106 35 104 35 C 102 35 102 24 91 22 Q 87 20 91 19 C 102 17 102 3 104 3 Z"
                }
            }
        }
    }
}
