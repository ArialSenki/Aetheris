pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Caelestia.Blobs
import Caelestia.Config
import Caelestia.State
import qs.components
import qs.components.containers
import qs.services
import qs.modules.bar

StyledWindow {
    id: root

    readonly property alias bar: bar
    readonly property alias interactionWrapper: interactions

    readonly property ScreenState screenState: ShellState.forScreen(screen)

    readonly property HyprlandMonitor monitor: screen ? Hypr.monitorFor(screen) : null
    readonly property HyprlandWorkspace specialWs: Hypr.specialWorkspaceFor(monitor)
    readonly property bool hasFullscreenOnNormalWs: Hypr.hasFullscreenWindowOnWs(monitor?.activeWorkspace)
    readonly property bool hasFullscreen: Hypr.hasFullscreenWindow(monitor)

    property real fsTransitionProg: hasFullscreen ? 1 : 0
    readonly property real sdfBorderOffset: 2 * fsTransitionProg // SDFs joins are not exact, so offset by 2px to ensure nothing shows
    readonly property real borderThickness: contentItem.Config.border.thickness * (1 - fsTransitionProg)
    readonly property real roundingScale: (RuntimeState.gameMode && GlobalConfig.utilities.gameMode.options["decoration:rounding"] === 0 ? 0 : 1) * (1 - fsTransitionProg)
    readonly property real shadowOpacity: 0.7 * (1 - fsTransitionProg)
    readonly property real borderLayoutThickness: hasFullscreen ? 0 : contentItem.Config.border.thickness

    property color surfaceColour: Colours.tPalette.m3surface

    readonly property int dragMaskPadding: {
        if (!screenState || menuOpen)
            return 0;

        if (specialWs || monitor?.activeWorkspace?.toplevels.values.length > 0)
            return 0;

        const thresholds = [];
        for (const panel of ["dashboard", "launcher", "session", "sidebar"])
            if (contentItem.Config[panel].enabled)
                thresholds.push(contentItem.Config[panel].dragThreshold);
        return Math.max(0, ...thresholds);
    }

    readonly property bool startOpen: !!screen && !hasFullscreen && !!screenState?.launcher
        && contentItem.Config.launcher.enabled
    readonly property bool menuOpen: !!screen && !hasFullscreen && !!screenState &&
        (startOpen || panels.popouts.isDetached || panels.popouts.pinnedPreview || screenState.session ||
         (screenState.dashboard && interactions.hoverPanel !== "dashboard") ||
         (screenState.sidebar && interactions.hoverPanel !== "sidebar") ||
         (panels.popouts.hasCurrent && panels.popouts.currentName === "wirelesspassword") ||
         (panels.popouts.currentName.startsWith("traymenu") && ((panels.popouts.current as StackView)?.depth ?? 0) > 1))
    readonly property bool backdrop: !!screen && !hasFullscreen && (menuOpen || ShellState.anyMenu)
    // Hover-open panels do not take keyboard focus. Give their input mask
    // priority over client decorations until the exit animation finishes.
    readonly property bool panelInput: backdrop || (!!screenState && !hasFullscreen &&
        (panels.dashboard.visible || panels.launcher.visible || panels.sidebar.visible ||
         panels.utilities.visible || panels.session.visible || panels.popouts.hasCurrent ||
         (interactions.containsMouse && (panels.notifications.visible || panels.osd.visible))))

    onMenuOpenChanged: if (menuOpen) ShellState.dismissMenus(root)
    onStartOpenChanged: if (startOpen && (panels.popouts.hasCurrent || panels.popouts.isDetached)) panels.popouts.close()

    function dismissMenus(): void {
        if (!screenState) return;
        screenState.launcher = false;
        screenState.session = false;
        screenState.sidebar = false;
        screenState.dashboard = false;
        panels.popouts.close();
        bar.closeTray();
    }

    function dismissOutside(x: real, y: real): void {
        if (!backdrop) return;
        if (menuOpen) {
            const inside = panel => {
                if (!panel?.visible) return false;
                const pt = panel.mapFromItem(root.contentItem,x,y);
                return pt.x >= 0 && pt.x < panel.width && pt.y >= 0 && pt.y < panel.height;
            };
            if ((startOpen && inside(panels.launcher)) || inside(panels.popoutsWrapper)
                || inside(panels.dashboard) || inside(panels.sidebar) || inside(panels.sessionWrapper)
                || inside(panels.utilities) || inside(panels.notifications) || interactions.onRail(x)) return;
            dismissMenus();
        }
        ShellState.dismissMenus(root);
    }

    // Do not infer a click from a lost Wayland grab. A client may request
    // focus while the user is still reading, typing or editing this panel.
    MouseArea {
        anchors.fill: parent
        z: 1000
        enabled: root.backdrop
        acceptedButtons: Qt.AllButtons
        onPressed: event => {
            root.dismissOutside(event.x, event.y);
            event.accepted = false;
        }
    }

    Region { id: menuRegion; item: root.contentItem }

    Shortcut {
        sequence: "Escape"
        enabled: root.menuOpen && !root.startOpen && !root.screenState.session
                 && !panels.popouts.isDetached && !panels.popouts.hasCurrent
        onActivated: root.dismissMenus()
    }

    Connections {
        target: Hyprland
        enabled: root.menuOpen
        function onRawEvent(event: HyprlandEvent): void {
            if (event.name === "sessionlock" || event.name === "workspace" || event.name === "workspacev2")
                root.dismissMenus();
        }
    }

    Connections {
        target: panels.dashboard
        ignoreUnknownSignals: true
        function onEditingRequested() {
            if (root.screenState?.dashboard) interactions.forgetHover("dashboard");
        }
    }

    onHasFullscreenChanged: {
        if (!screenState || !hasFullscreen) return;
        screenState.launcher = false;
        screenState.session = false;
        screenState.dashboard = false;
        screenState.utilities = false;
        screenState.sidebar = false;
        panels.popouts.close();
    }

    name: "drawers"
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: panelInput || (fsTransitionProg > 0 && contentItem.Config.general.showOverFullscreen)
                         || (specialWs && hasFullscreenOnNormalWs) ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.keyboardFocus: menuOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    mask: hasFullscreen ? emptyRegion : backdrop ? menuRegion : regions

    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true

    Behavior on fsTransitionProg {
        enabled: !Motion.reduced
        Anim { type: Anim.FastEffects }
    }

    Behavior on surfaceColour {
        CAnim {}
    }

    Region {
        id: emptyRegion

        x: panels.notifications.x + panels.x
        y: panels.notifications.y + root.borderThickness
        width: panels.notifications.width
        height: panels.notifications.height

        Region {
            x: bar.rightSide ? 0 : root.width - width
            y: panels.osdWrapper.y + root.borderThickness
            width: panels.osdWrapper.width
            height: panels.osd.height
        }
    }

    Regions {
        id: regions

        bar: bar
        panels: panels
        win: root
    }

    StyledRect {
        anchors.fill: parent
        opacity: (root.screenState?.session && Config.session.enabled) || panels.popouts.detachedMode !== "" ? 0.5 : 0
        color: Colours.palette.m3scrim

        Behavior on opacity {
            Anim {
                type: Anim.SlowEffects
            }
        }
    }

    Item {
        anchors.fill: parent
        opacity: root.surfaceColour.a * EdgeSettings.profile(root.screen).opacity
        Behavior on opacity { Anim { type: Anim.FastEffects } }
        layer.enabled: !!root.screenState && root.shadowOpacity > 0 && !GameLoad.conserve
        layer.effect: MultiEffect {
            shadowEnabled: true
            blurMax: 15
            shadowColor: Qt.alpha(Colours.palette.m3shadow, Math.max(0, root.shadowOpacity))
        }

        BlobGroup {
            id: blobGroup

            color: root.surfaceColour
            smoothing: root.contentItem.Config.border.smoothing
        }

        BlobInvertedRect {
            anchors.fill: parent
            anchors.margins: -50 // Make border thicker to smooth out bulge from closed drawers
            group: blobGroup
            radius: Config.border.rounding * root.roundingScale
            borderLeft: (bar.rightSide ? root.borderThickness : bar.implicitWidth) - anchors.margins - root.sdfBorderOffset
            borderRight: (bar.rightSide ? bar.implicitWidth : root.borderThickness) - anchors.margins - root.sdfBorderOffset
            borderTop: root.borderThickness - anchors.margins - root.sdfBorderOffset
            borderBottom: root.borderThickness - anchors.margins - root.sdfBorderOffset
        }

        PanelBg {
            id: dashBg

            panel: panels.dashboard
            deformAmount: 0.1
        }

        PanelBg {
            id: launcherBg

            panel: panels.launcher
            deformAmount: 0.1
        }

        PanelBg {
            id: sessionBg

            panel: panels.sessionWrapper
            deformAmount: 0.2
            x: panels.sessionWrapper.x + panels.session.x + panels.x
            implicitWidth: panels.session.width
        }

        PanelBg {
            id: sidebarBg

            panel: panels.sidebar
            deformAmount: 0.03
            implicitHeight: panel.height * (1 / rawDeformMatrix.m22) + 2
            exclude: panels.sidebar.offsetScale > 0.08 ? [] : [utilsBg]
            bottomLeftRadius: Math.max(0, Math.min(1, panels.sidebar.offsetScale / 0.3)) * radius
        }

        PanelBg {
            id: osdBg

            panel: panels.osdWrapper
            deformAmount: 0.25
            x: panels.osdWrapper.x + panels.osd.x + panels.x
            implicitWidth: panels.osd.width
        }

        PanelBg {
            id: notifsBg

            panel: panels.notifications
        }

        PanelBg {
            id: utilsBg

            panel: panels.utilities
            deformAmount: panels.sidebar.visible ? 0.1 : 0.15
            exclude: panels.sidebar.offsetScale > 0.08 ? [] : [sidebarBg]
            topLeftRadius: Math.max(0, Math.min(1, panels.sidebar.offsetScale / 0.3)) * radius
        }

        PanelBg {
            id: popoutBg

            // Extra width to prevent vertical movement deformation partially detaching panel from bar
            property real extraWidth: panels.popouts.isDetached ? 0 : 0.2

            panel: panels.popoutsWrapper
            deformAmount: panels.popouts.isDetached ? 0.05 : panels.popouts.hasCurrent ? 0.15 : 0.1
            x: panels.popoutsWrapper.x + panels.popouts.x + panels.x - (bar.rightSide ? 0 : panels.popouts.width * extraWidth)
            implicitWidth: panels.popouts.width * (1 + extraWidth)

            Behavior on extraWidth {
                Anim {}
            }
        }
    }

    Interactions {
        id: interactions

        screen: root.screen
        popouts: panels.popouts
        screenState: root.screenState
        panels: panels
        bar: bar
        borderThickness: root.borderLayoutThickness
        fullscreen: root.hasFullscreen
        // Windowed games suppress automatic edge triggers on their own display.
        // Leave explicit shortcuts and the visible bar available.
        gameFocused: {
            if (!root.monitor || root.monitor !== Hypr.focusedMonitor)
                return false;
            const info = Hypr.activeToplevel?.lastIpcObject;
            return info?.contentType === "game" || (!Hypr.isOrganizer(info) && /^(?:steam_app_\d+|gamescope)$/i.test(info?.class ?? ""));
        }

        Panels {
            id: panels

            screen: root.screen
            screenState: root.screenState
            bar: bar
            borderThickness: root.borderThickness

            utilities.horizontalStretch: (sidebarBg.rawDeformMatrix.m11 - 1) / 2 + 1
            utilities.deformMatrix: utilsBg.rawDeformMatrix

            dashboard.transform: Matrix4x4 {
                matrix: dashBg.deformMatrix
            }
            launcher.transform: Matrix4x4 {
                matrix: launcherBg.deformMatrix
            }
            session.transform: Matrix4x4 {
                matrix: sessionBg.deformMatrix
            }
            sidebar.transform: Matrix4x4 {
                matrix: sidebarBg.deformMatrix
            }
            osd.transform: Matrix4x4 {
                matrix: osdBg.deformMatrix
            }
            notifications.transform: Matrix4x4 {
                matrix: notifsBg.deformMatrix
            }
            utilities.transform: Matrix4x4 {
                matrix: utilsBg.deformMatrix
            }
            popouts.transform: Matrix4x4 {
                matrix: popoutBg.deformMatrix
            }
        }

        BarWrapper {
            id: bar
            x: rightSide ? parent.width - width : 0

            anchors.top: parent.top
            anchors.bottom: parent.bottom

            screen: root.screen
            screenState: root.screenState
            popouts: panels.popouts

            fullscreen: root.hasFullscreen
        }
    }

    Loader {
        anchors.fill: parent
        asynchronous: true
        active: !!root.screenState && Config.border.screenRounding * root.roundingScale > 0

        sourceComponent: ScreenCorners {
            radius: Config.border.screenRounding * root.roundingScale
        }
    }

    ShellState.ComponentRef {
        screen: root.screen
        slot: "rootWindow"
        component: root
    }

    ShellState.ComponentRef {
        screen: root.screen
        slot: "interactionWrapper"
        component: interactions
    }

    ShellState.ComponentRef {
        screen: root.screen
        slot: "bar"
        component: bar
    }

    ShellState.ComponentRef {
        screen: root.screen
        slot: "panels"
        component: panels
    }

    component PanelBg: BlobRect {
        required property Item panel
        property real deformAmount: 0.15

        group: blobGroup
        x: panel.x + panels.x
        y: panel.y + root.borderThickness
        implicitWidth: panel.width
        implicitHeight: panel.height
        radius: Tokens.rounding.extraLarge
        deformScale: Motion.distance(deformAmount * Config.appearance.deformScale) / 10000
    }
}
