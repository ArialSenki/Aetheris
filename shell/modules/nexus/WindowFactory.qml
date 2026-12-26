pragma Singleton

import QtQuick
import Quickshell
import Caelestia.Config
import Caelestia.I18n
import qs.components
import qs.services
import qs.modules.nexus

Singleton {
    id: root

    function create(parent: Item, props: var): void {
        nexusComp.createObject(parent ?? dummy, props);
    }

    QtObject {
        id: dummy
    }

    Component {
        id: nexusComp

        FloatingWindow {
            id: win
            property int initialPage: 5
            property int initialSubPage: 0

            Component.onCompleted: {
                if ((initialPage === 0 && [5, 6].includes(initialSubPage)) || (initialPage === 7 && initialSubPage === 3) || (initialPage === 9 && initialSubPage === 1))
                    nexus.nState.openSubPage(initialSubPage);
            }

            color: Colours.tPalette.m3surface
            surfaceFormat.opaque: false

            onVisibleChanged: {
                if (!visible)
                    destroy();
            }

            implicitWidth: nexus.implicitWidth
            implicitHeight: nexus.implicitHeight

            minimumSize.width: contentItem.Tokens.sizes.nexus.minWidth
            minimumSize.height: contentItem.Tokens.sizes.nexus.minHeight

            contentItem.Config.screen: screen?.name ?? ""
            contentItem.Tokens.screen: screen?.name ?? ""

            title: Tr.tr("Nexus — %1").arg(PageRegistry.pages[nexus.nState.currentPageIdx].label)

            Nexus {
                id: nexus

                anchors.fill: parent
                nState.screen: win.screen
                nState.isWindow: true
                nState.currentPageIdx: win.initialPage
                onClose: win.destroy()
            }

            Behavior on color {
                CAnim {}
            }
        }
    }
}
