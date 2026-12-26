pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

// Keep this behind interactive children. Only an unclaimed left press in the
// header may ask the compositor to move this particular floating window.
MouseArea {
    id: root

    property bool movable: true
    property bool moveRequested
    property point origin

    acceptedButtons: Qt.LeftButton
    onPressed: mouse => {
        moveRequested = false;
        origin = Qt.point(mouse.x, mouse.y);
    }
    onPositionChanged: mouse => {
        if (!movable || moveRequested || !pressed || !(mouse.buttons & Qt.LeftButton))
            return;
        const distance = Math.abs(mouse.x - origin.x) + Math.abs(mouse.y - origin.y);
        if (distance < Math.max(1, Qt.styleHints.startDragDistance))
            return;
        const win = root.QsWindow.window as FloatingWindow;
        if (!win || !win.visible || win.fullscreen)
            return;
        // Submit once, while Wayland's original button serial is still valid.
        // Do not write x/y or warp the pointer, even across different scales.
        moveRequested = true;
        win.startSystemMove();
    }
}
