//@ pragma Env QML_IMPORT_PATH=@AETHERIS@/lib/qt6/qml
//@ pragma DefaultEnv QS_NO_RELOAD_POPUP=1
//@ pragma DefaultEnv QS_DROP_EXPENSIVE_FONTS=1
//@ pragma DefaultEnv QSG_RENDER_LOOP=threaded
//@ pragma DefaultEnv QT_QUICK_FLICKABLE_WHEEL_DECELERATION=10000

import Castellano 1.0
import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.Config
import qs.services
import qs.modules.areapicker
import qs.modules.background
import qs.modules.clipboard
import qs.modules.drawers
import qs.modules.lock
import qs.modules.windowpicker
import qs.daemons
import qs.modules.nexus as Settings

ShellRoot {
    id: root

    settings.watchFiles: false

    Component.onCompleted: {
        // Force certain singletons to load on shell init instead of lazily
        Notifs;
        Players;
        Brightness;
        Settings.DisplayState.refresh();
        Qt.callLater(() => StartMenu);
        Weather.reload();

        if (GlobalConfig.utilities.vpn.enabled)
            VPN;
    }

    FontLoader {
        source: Quickshell.shellPath("assets/google-sans-flex/GoogleSansFlex-VariableFont_GRAD,ROND,opsz,slnt,wdth,wght.ttf")
    }

    Binding {
        target: ShellState
        property: "shellRoot"
        value: root
    }

    // Diagnóstico de solo lectura al arrancar. No interactúa con PAM.
    Process {
        running: true
        command: ["/usr/bin/bash", "@AETHERIS@/lib/mantenimiento/comprobar-bloqueo", "--aviso"]
        stdout: StdioCollector {
            onStreamFinished: { if (text.trim()) console.info(text.trim()); }
        }
    }

    // Modules
    Background {}
    ClipboardPanel { id: historyPanel }
    Settings.DisplayIdentification {}
    Drawers {}
    AreaPicker {}
    SnapAssist { id: assistant }
    WindowPicker {
        onStarting: {
            historyPanel.close();
            ShellState.dismissMenus(null);
            assistant.cancel();
            keyboardLayouts.finish(false);
        }
    }
    SnapPreview {}
    SnapLayouts {}
    KeyboardLayouts { id: keyboardLayouts }
    SnapDivider {}
    WindowHandles {}
    WindowControls {}

    Loader {
        active: Config.lock.enabled
        sourceComponent: Lock {}
    }

    // Daemons
    Shortcuts {}
    BatteryMonitor {}
    GameMode {}
    IdleInhibit {}
    IdleMonitors {}
}
