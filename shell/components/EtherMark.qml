pragma ComponentBehavior: Bound
import QtQuick

// A single clock drives the two light trails, the star field and the pulse.
// The resting layers follow the same paint order as assets/eter.svg.
Item {
    id: root
    property real phase: 0
    readonly property real unit: width / 128
    readonly property bool detailed: width >= 38
    readonly property bool moving: phase > 0 && phase < 1

    function pulse(start: real, end: real): real {
        if (phase <= start || phase >= end) return 0;
        const s = Math.sin(Math.PI * (phase - start) / (end - start));
        return s * s;
    }

    readonly property real tide: pulse(0, 0.72)
    readonly property real flare: pulse(0.48, 0.94)
    readonly property real settle: pulse(0.68, 1)
    // The crescents lag behind the tilted ring. Both accelerate smoothly,
    // completing the same turn as the core with zero velocity at rest.
    readonly property real turn: phase >= 1 ? 0 : 360 * phase * phase * (3 - 2 * phase)
    readonly property real separation: pulse(0, 1)
    readonly property real crescentAngle: turn - 42 * separation
    readonly property real orbitAngle: turn + 20 * separation
    readonly property real coreAngle: turn + 4 * separation
    readonly property real trace: Math.min(1, Math.min(phase, 1 - phase) * 12)
    readonly property real skyOpacity: 1 - 0.42 * tide

    function ease(t: real): real {
        const u = Math.max(0, Math.min(1, t));
        return u * u * (3 - 2 * u);
    }
    readonly property real open: ease(phase / 0.128) * ease((1 - phase) / 0.128)
    // Orthographic XY projection of a rotation about an inclined unit
    // axis. The axes face the viewer enough to keep both cutouts open.
    function project(angle: real, bearing: real, inclination: real): matrix4x4 {
        const rad = Math.PI / 180;
        const x = Math.sin(inclination * rad) * Math.cos(bearing * rad);
        const y = Math.sin(inclination * rad) * Math.sin(bearing * rad);
        const z = Math.cos(inclination * rad);
        const c = Math.cos(angle * rad), s = Math.sin(angle * rad);
        const a = c + x*x*(1-c), b = x*y*(1-c) - z*s;
        const d = x*y*(1-c) + z*s, e = c + y*y*(1-c);
        return Qt.matrix4x4(a, b, 0, (1-a)*width/2 - b*height/2,
                            d, e, 0, (1-e)*height/2 - d*width/2,
                            0, 0, 1, 0, 0, 0, 0, 1);
    }
    readonly property matrix4x4 outerPlane: project(orbitAngle, -34, 24)
    readonly property matrix4x4 innerPlane: project(crescentAngle, 56, 27)

    // Anchor the sky to the projected major axis, not the unprojected
    // angle. Keep a constant angular separation between tips and stars.
    readonly property real skyAngle: {
        if (!moving) return 0;
        const a = -34 * Math.PI / 180;
        const x = outerPlane.m11 * Math.cos(a) + outerPlane.m12 * Math.sin(a);
        const y = outerPlane.m21 * Math.cos(a) + outerPlane.m22 * Math.sin(a);
        const delta = orbitAngle * Math.PI / 180 + a;
        return orbitAngle - 6 * tide + Math.atan2(y * Math.cos(delta) - x * Math.sin(delta),
                                        x * Math.cos(delta) + y * Math.sin(delta)) * 180 / Math.PI;
    }

    // Follow the projected arcs in the constellation's rotating frame,
    // keeping the stars on the outer edge even at maximum inclination.
    function node(x: real, y: real, weight: real, inner: bool): point {
        const plane = inner ? innerPlane : outerPlane;
        const dx = x - 64, dy = y - 64;
        const px = plane.m11 * dx + plane.m12 * dy;
        const py = plane.m21 * dx + plane.m22 * dy;
        const a = skyAngle * Math.PI / 180;
        const u = px * Math.cos(a) + py * Math.sin(a);
        const v = py * Math.cos(a) - px * Math.sin(a);
        const bx = dx + weight * (u - dx), by = dy + weight * (v - dy);
        const k = 1 + open * Math.max(0, 56 / Math.hypot(bx, by) - 1);
        return Qt.point(64 + bx*k, 64 + by*k);
    }
    readonly property var pathNodes: [node(10,58,0.22,false), node(14,29,0.30,true),
                                     node(29,25,0.34,true), node(44,9,0.39,true),
                                     node(86,13,0.18,false), Qt.point(99,18)]

    component Ink: Image {
        anchors.fill: parent
        sourceSize: Qt.size(256, 256)
        mipmap: true
        smooth: true
    }

    // Sweep light along the original tapered strokes. The highlight is
    // drawn in the same local coordinates and shares its parent's transform.
    component Glint: Image {
        required property bool inner
        readonly property real t: root.ease((root.phase - (inner ? 0.23 : 0.06)) / 0.67)
        readonly property real q: 1 - t
        readonly property real a: q*q*q
        readonly property real b: 3*q*q*t
        readonly property real c: 3*q*t*t
        readonly property real d: t*t*t
        readonly property real px: inner ? 27*a + 18*b + 56*c + 89*d : 77*a + 130*b + 132*c + 79*d
        readonly property real py: inner ? 68*a + 36*b + 10*c + 23*d : 46*a + 12*b + 33*c + 73*d
        width: (inner ? 20 : 24) * root.unit
        height: width
        x: px * root.unit - width/2
        y: py * root.unit - height/2
        source: "../assets/eter/glint.svg"
        opacity: Math.sin(Math.PI * t)
        visible: opacity > 0.001
        mipmap: true
    }

    Ink {
        source: "../assets/eter/veil.svg"
        scale: 1 - 0.3 * root.tide + 0.45 * root.flare
    }
    Ink {
        source: "../assets/eter/crescents.svg"
        transform: Matrix4x4 { matrix: root.innerPlane }
        Glint { inner: true }
    }
    Ink {
        source: "../assets/eter/orbit.svg"
        transform: Matrix4x4 { matrix: root.outerPlane }
        Glint { inner: false }
    }
    Ink {
        source: "../assets/eter/nova.svg"
        scale: 1 - 0.34 * root.tide + 0.22 * root.flare - 0.05 * root.settle
        rotation: root.coreAngle
    }
    Ink {
        source: "../assets/eter/constellation.svg"
        rotation: root.skyAngle
        opacity: (1 - root.trace) * root.skyOpacity
    }
    Ink {
        source: "../assets/eter/satellite.svg"
        rotation: root.skyAngle
        opacity: 1 - 0.52 * root.pulse(0, 0.42)
    }

    Repeater {
        model: root.detailed ? 3 : 1
        Ink {
            required property int index
            source: "../assets/eter/dust" + index + ".svg"
            opacity: 1 - 0.8 * root.pulse(0.19 * index, 0.39 + 0.19 * index)
                       - 0.55 * root.pulse(0.53 + 0.08 * index, 0.83 + 0.08 * index)
        }
    }

    // Mirror the same six nodes around the centre of the emblem.
    component Trail: Item {
        anchors.fill: parent
        required property bool blue
        readonly property var points: root.pathNodes
        readonly property var times: [0, 0.108, 0.177, 0.264, 0.406, 0.48]
        id: trail

        Repeater {
            model: 5
            Rectangle {
                required property int index
                readonly property point a: trail.points[index]
                readonly property point b: trail.points[index + 1]
                readonly property real length: Math.hypot(b.x - a.x, b.y - a.y)
                readonly property real progress: Math.max(0, Math.min(1,
                    (root.phase - trail.times[index]) / (trail.times[index + 1] - trail.times[index])))
                x: a.x * root.unit
                y: a.y * root.unit - height / 2
                width: length * root.unit
                height: 1.55 * root.unit
                transformOrigin: Item.Left
                rotation: Math.atan2(b.y - a.y, b.x - a.x) * 180 / Math.PI
                color: trail.blue ? "#89ceff" : "#c9a6ff"
                opacity: root.skyOpacity * root.trace
                antialiasing: true

                Rectangle {
                    width: parent.width * parent.progress
                    height: parent.height
                    color: "#f6fdff"
                    opacity: 1 - Math.min(1, Math.max(0, (root.phase - trail.times[parent.index+1]) / 0.19))
                    antialiasing: true
                }
            }
        }
        Repeater {
            model: 5
            Item {
                required property int index
                x: trail.points[index].x * root.unit - width / 2
                y: trail.points[index].y * root.unit - height / 2
                width: (index === 3 ? 14 : index === 1 ? 7 : 5) * root.unit
                height: width
                opacity: root.skyOpacity * root.trace
                Rectangle {
                    anchors.fill: parent
                    visible: parent.index !== 3
                    color: trail.blue ? "#9ddfff" : "#be99ff"
                    radius: width / 2
                    antialiasing: true
                }
                Image {
                    anchors.fill: parent
                    visible: parent.index === 3
                    source: !visible ? "" : trail.blue ? "../assets/eter/node-blue.svg" : "../assets/eter/node.svg"
                    sourceSize: Qt.size(48, 48)
                    mipmap: true
                }
            }
        }
        Repeater {
            model: 6
            Image {
                required property int index
                readonly property real flash: root.pulse(Math.max(0, trail.times[index] - 0.07), trail.times[index] + (index === 5 ? 0.22 : 0.12))
                source: "../assets/eter/glint.svg"
                x: trail.points[index].x * root.unit - width / 2
                y: trail.points[index].y * root.unit - height / 2
                width: (index === 5 ? 38 : 23) * root.unit
                height: width
                scale: 0.35 + flash * 0.65
                opacity: flash
                rotation: 32 * flash
                mipmap: true
            }
        }
    }

    Loader {
        anchors.fill: parent
        active: root.moving
        sourceComponent: Item {
            Item {
                anchors.fill: parent
                rotation: root.skyAngle
                Trail { blue: false }
                Trail { blue: true; rotation: 180 }
            }
            Ink {
                source: "../assets/eter/glint.svg"
                opacity: 0.53 * root.flare
                scale: 0.22 + 0.64 * root.flare
                rotation: 90 + root.coreAngle
            }
        }
    }
}
