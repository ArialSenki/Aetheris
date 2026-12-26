pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.Config
import qs.components.misc
import qs.services

Singleton {
    id: root

    property list<var> ddcMonitors: []
    readonly property var ddcMonitorMap: {
        const map = {};
        for (const m of ddcMonitors)
            map[m.connector] = m;
        return map;
    }
    readonly property list<Monitor> monitors: variants.instances.filter(m => !!m?.modelData)
    property int topologyRevision
    property bool appleDisplayPresent: false

    function getMonitorForScreen(screen: ShellScreen): var {
        return screen ? monitors.find(m => m?.modelData === screen) ?? null : null;
    }

    function getMonitor(query: string): var {
        if (query === "active") {
            return monitors.find(m => m?.modelData && Hypr.monitorFor(m.modelData)?.focused) ?? null;
        }

        if (query.startsWith("model:")) {
            const model = query.slice(6);
            return monitors.find(m => m?.modelData?.model === model) ?? null;
        }

        if (query.startsWith("serial:")) {
            const serial = query.slice(7);
            return monitors.find(m => m?.modelData?.serialNumber === serial) ?? null;
        }

        if (query.startsWith("id:")) {
            const id = parseInt(query.slice(3), 10);
            return monitors.find(m => m?.modelData && Hypr.monitorFor(m.modelData)?.id === id) ?? null;
        }

        return monitors.find(m => m?.modelData?.name === query) ?? null;
    }

    function increaseBrightness(): void {
        const monitor = getMonitor("active");
        if (monitor)
            monitor.setBrightness(monitor.brightness + GlobalConfig.services.brightnessIncrement);
    }

    function decreaseBrightness(): void {
        const monitor = getMonitor("active");
        if (monitor)
            monitor.setBrightness(monitor.brightness - GlobalConfig.services.brightnessIncrement);
    }

    function parseDdc(text: string): var {
        const entries = [];
        // A missing blank line between records must not pair another panel's
        // connector with an incomplete bus record.
        let current = null;
        for (const line of text.split(/\r?\n/)) {
            if (/^\S/.test(line)) {
                current = /^Display\s+\d+/.test(line) ? {} : null;
                continue;
            }
            if (!current) continue;
            const bus = line.match(/^\s*I2C bus:\s*\/dev\/i2c-(\d+)/);
            const port = line.match(/^\s*DRM connector:\s*(?:card\d+-)?(\S+)/);
            if (bus) current.busNum = bus[1];
            if (port) current.connector = port[1];
            if (current.busNum && current.connector) {
                entries.push(current);
                current = null;
            }
        }
        return entries;
    }

    onMonitorsChanged: {
        ++topologyRevision;
        // Never reuse a bus for a replacement panel on the same connector.
        ddcMonitors = ddcMonitors.filter(d => monitors.some(m => m.modelData === d.screen));
        detectDelay.restart();
    }

    Timer {
        id: detectDelay
        interval: 180
        onTriggered: {
            if (!root.monitors.length || ddcProc.running)
                return;
            ddcProc.revision = root.topologyRevision;
            ddcProc.running = true;
        }
    }

    Variants {
        id: variants

        model: Quickshell.screens // Don't respect excluded screens cause ipc

        Monitor {}
    }

    Process {
        running: true
        command: ["sh", "-c", "asdbctl get"] // To avoid warnings if asdbctl is not installed
        stdout: StdioCollector {
            onStreamFinished: root.appleDisplayPresent = text.trim().length > 0
        }
    }

    Process {
        id: ddcProc

        property int revision
        command: ["ddcutil", "detect", "--brief"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (ddcProc.revision !== root.topologyRevision)
                    return;
                const current = [];
                for (const info of root.parseDdc(text)) {
                    const screen = root.getMonitor(info.connector)?.modelData;
                    if (screen)
                        current.push({ busNum: info.busNum, connector: info.connector, screen });
                }
                root.ddcMonitors = current;
            }
        }
        onExited: {
            if (revision !== root.topologyRevision && !detectDelay.running)
                detectDelay.start();
        }
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "brightnessUp"
        description: "Increase brightness"
        onPressed: root.increaseBrightness()
    }

    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "brightnessDown"
        description: "Decrease brightness"
        onPressed: root.decreaseBrightness()
    }

    IpcHandler {
        function get(): real {
            return getFor("active");
        }

        // Allows searching by active/model/serial/id/name
        function getFor(query: string): real {
            return root.getMonitor(query)?.brightness ?? -1;
        }

        function set(value: string): string {
            return setFor("active", value);
        }

        // Handles brightness value like brightnessctl: 0.1, +0.1, 0.1-, 10%, +10%, 10%-
        function setFor(query: string, value: string): string {
            const monitor = root.getMonitor(query);
            if (!monitor?.modelData)
                return "Invalid monitor: " + query;

            let targetBrightness;
            if (value.endsWith("%-")) {
                const percent = parseFloat(value.slice(0, -2));
                targetBrightness = monitor.brightness - (percent / 100);
            } else if (value.startsWith("+") && value.endsWith("%")) {
                const percent = parseFloat(value.slice(1, -1));
                targetBrightness = monitor.brightness + (percent / 100);
            } else if (value.endsWith("%")) {
                const percent = parseFloat(value.slice(0, -1));
                targetBrightness = percent / 100;
            } else if (value.startsWith("+")) {
                const increment = parseFloat(value.slice(1));
                targetBrightness = monitor.brightness + increment;
            } else if (value.endsWith("-")) {
                const decrement = parseFloat(value.slice(0, -1));
                targetBrightness = monitor.brightness - decrement;
            } else if (value.includes("%") || value.includes("-") || value.includes("+")) {
                return `Invalid brightness format: ${value}\nExpected: 0.1, +0.1, 0.1-, 10%, +10%, 10%-`;
            } else {
                targetBrightness = parseFloat(value);
            }

            if (isNaN(targetBrightness))
                return `Failed to parse value: ${value}\nExpected: 0.1, +0.1, 0.1-, 10%, +10%, 10%-`;

            monitor.setBrightness(targetBrightness);

            return `Set monitor ${monitor.modelData.name} brightness to ${+monitor.brightness.toFixed(2)}`;
        }

        target: "brightness"
    }

    component Monitor: QtObject {
        id: monitor

        required property ShellScreen modelData
        readonly property var ddcInfo: {
            const info = modelData ? root.ddcMonitorMap[modelData.name] : null;
            return info && info.screen === modelData ? info : null;
        }
        readonly property bool isDdc: ddcInfo !== null
        readonly property string busNum: ddcInfo?.busNum ?? ""
        readonly property bool isAppleDisplay: root.appleDisplayPresent && !!modelData?.model?.startsWith("StudioDisplay")
        property real brightness
        property real queuedBrightness: NaN
        readonly property string deviceKey: !modelData ? "" : isAppleDisplay ? "apple" : isDdc ? "ddc:" + busNum : "backlight"
        property int revision

        readonly property Process initProc: Process {
            property int revision
            property string deviceKey
            stdout: StdioCollector {
                onStreamFinished: {
                    if (!monitor.modelData || monitor.revision !== monitor.initProc.revision)
                        return;
                    const fields = text.trim().split(/\s+/);
                    const value = monitor.isAppleDisplay ? Number(fields[0]) / 101 : Number(fields[3]) / Number(fields[4]);
                    if (text.trim() && Number.isFinite(value) && value >= 0 && value <= 1)
                        monitor.brightness = value;
                }
            }
            onExited: {
                if (monitor.modelData && deviceKey !== monitor.deviceKey)
                    Qt.callLater(monitor.initBrightness);
            }
        }

        readonly property Timer timer: Timer {
            interval: 500
            onTriggered: {
                if (monitor.modelData && monitor.isDdc && !isNaN(monitor.queuedBrightness)) {
                    monitor.setBrightness(monitor.queuedBrightness);
                    monitor.queuedBrightness = NaN;
                }
            }
        }

        function setBrightness(value: real): void {
            if (!modelData || !Number.isFinite(value))
                return;
            value = Math.max(0, Math.min(1, value));
            const rounded = Math.round(value * 100);
            if (isDdc && timer.running) {
                queuedBrightness = value;
                return;
            }
            if (Math.round(brightness * 100) === rounded)
                return;

            ++revision;
            brightness = value;

            if (isAppleDisplay)
                Quickshell.execDetached(["asdbctl", "set", rounded]);
            else if (isDdc)
                Quickshell.execDetached(["ddcutil", "-b", busNum, "setvcp", "10", rounded]);
            else
                Quickshell.execDetached(["brightnessctl", "s", `${rounded}%`]);

            if (isDdc)
                timer.restart();
        }

        function initBrightness(): void {
            if (!modelData || initProc.running)
                return;
            initProc.deviceKey = deviceKey;
            initProc.revision = revision;
            if (isAppleDisplay)
                initProc.command = ["asdbctl", "get"];
            else if (isDdc)
                initProc.command = ["ddcutil", "-b", busNum, "getvcp", "10", "--brief"];
            else
                initProc.command = ["sh", "-c", "echo a b c $(brightnessctl g) $(brightnessctl m)"];

            initProc.running = true;
        }

        onDeviceKeyChanged: {
            ++revision;
            timer.stop();
            queuedBrightness = NaN;
            if (deviceKey)
                Qt.callLater(initBrightness);
        }
        Component.onCompleted: Qt.callLater(initBrightness)
    }
}
