import QtQuick

QtObject {
    property QtObject client
    property Item task
    property bool onRight
    property QtObject trayItem
    property var passwordNetwork: null
    property string audioControl
    property string currentName
    onCurrentNameChanged: if (currentName !== "wirelesspassword") passwordNetwork = null
    property bool hasCurrent
    onHasCurrentChanged: if (!hasCurrent) passwordNetwork = null

    signal detachRequested(mode: string)
}
