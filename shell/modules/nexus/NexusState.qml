import QtQuick
import Quickshell
import Quickshell.Bluetooth

QtObject {
    property ShellScreen screen
    property bool isWindow
    property bool animatingContainer
    property int currentPageIdx
    property list<int> subPageIdxStack
    // Per-window section history. A subpage always gets the first Back.
    property var past: []
    property var future: []
    property int trackedPage: -1
    property bool navigating: false
    readonly property bool canBack: subPageIdxStack.length > 0 || past.length > 0
    readonly property bool canForward: subPageIdxStack.length === 0 && future.length > 0
    Component.onCompleted: trackedPage = currentPageIdx
    property bool searchOpen
    property string selectedBackup

    property string selectedWallpaperCategory
    property BluetoothDevice selectedBtDevice
    property DesktopEntry selectedApp
    property int editingVpnIndex: -1
    property string selectedNetworkSsid
    property string selectedEthernetInterface
    property bool networkDetailsFromSaved

    signal close
    signal subPageOpened(idx: int)
    signal subPageClosed
    signal sectionReselected

    function openSubPage(idx: int): void {
        subPageIdxStack.push(idx);
        subPageOpened(idx);
    }

    function closeSubPage(): void {
        subPageClosed();
        subPageIdxStack.pop();
    }

    function back() {
        if (subPageIdxStack.length) { closeSubPage(); return; }
        if (!past.length) return;
        navigating = true;
        future = [...future, currentPageIdx];
        currentPageIdx = past[past.length - 1];
        past = past.slice(0, -1);
        navigating = false;
    }

    function forward() {
        if (!canForward) return;
        navigating = true;
        past = [...past, currentPageIdx];
        currentPageIdx = future[future.length - 1];
        future = future.slice(0, -1);
        navigating = false;
    }

    onCurrentPageIdxChanged: {
        subPageIdxStack.length = 0;
        if (!navigating && trackedPage >= 0 && trackedPage !== currentPageIdx) {
            past = [...past.slice(-31), trackedPage];
            future = [];
        }
        trackedPage = currentPageIdx;
    }
}
