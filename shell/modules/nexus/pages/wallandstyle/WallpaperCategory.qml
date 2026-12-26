pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import Caelestia.Models
import qs.services
import qs.modules.nexus.common

PageBase {
    id: root

    title: {
        const c = nState.selectedWallpaperCategory;
        return c.slice(0, 1).toUpperCase() + c.slice(1);
    }
    isSubPage: true

    GridLayout {
        id: gallery
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        width: root.cappedWidth

        columns: Math.max(1, Math.min(Config.nexus.wallpapersPerRow, Math.floor(root.cappedWidth / 144)))
        uniformCellWidths: true
        rowSpacing: Tokens.spacing.medium
        columnSpacing: Tokens.spacing.large

        Repeater {
            id: photos
            model: {
                const walls = Wallpapers.list.filter(w => Wallpapers.getCategoryFor(w) === root.nState.selectedWallpaperCategory).sort((a, b) => a.name.localeCompare(b.name));
                return walls;
            }

            WallChoice {
                required property FileSystemEntry modelData

                source: String(modelData?.path ?? "")
                text: modelData?.name ?? ""
                onClicked: {
                    Wallpapers.setWallpaper(modelData.path);
                    root.nState.closeSubPage();
                    root.nState.closeSubPage();
                }
            }
        }
        Repeater {
            model: photos.count ? Math.max(0, gallery.columns - photos.count) : 0
            Item { Layout.fillWidth: true }
        }
        InfoRow {
            first: true
            last: true
            visible: !photos.count
            icon: "hide_image"
            label: "Esta carpeta ya no contiene fondos"
        }
    }
}
