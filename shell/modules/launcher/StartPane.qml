pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls as QQC
import Quickshell
import qs.utils
import Quickshell.Widgets
import Caelestia.Config
import qs.components
import qs.components.controls
import qs.services
import qs.modules.bar.components as Tasks
import qs.modules.launcher.services
import qs.modules.nexus as Settings

Item {
    id: root
    required property ScreenState screenState
    required property SearchBar search
    required property real availableHeight
    required property bool editing
    signal editRequested(bool enabled)
    property bool hiddenOnly: false
    property int page: 0
    property int pinIndex: 0
    property bool inGrid: false
    readonly property int columns: Math.max(2, Math.min(6, Math.floor(width / 94)))
    readonly property int tileHeight: Math.max(78, Math.round(Tokens.sizes.launcher.itemHeight * 1.49))
    readonly property int rowHeight: Math.max(48, Tokens.sizes.launcher.itemHeight)
    readonly property int rows: StartMenu.options.rows === 2 && availableHeight > 420 ? 2 : 1
    readonly property int capacity: columns * rows
    readonly property bool suggest: !StartMenu.pins.length && StartMenu.options.suggestions && !editing
    readonly property var shortcuts: {
        if (!suggest) return StartMenu.pins;
        const library = Apps.ranked;
        const defaults = ["caelestia-ajustes", "thunar", "foot", "brave-browser", "brave-origin", "steam"];
        const suggested = [...Apps.frequent, ...defaults.map(id => library.find(a => a.id.toLowerCase() === id)), ...library];
        return [...new Set(suggested.filter(Boolean))].slice(0,columns);
    }
    readonly property var entries: shortcuts.slice(page * capacity, (page + 1) * capacity)
    readonly property int pageCount: Math.max(1, Math.ceil(shortcuts.length / capacity))
    readonly property bool showGrid: !hiddenOnly && availableHeight >= 295 && shortcuts.length > 0
    readonly property string query: editing ? StartMenu.normalize(search.text) : ""
    readonly property var results: {
        if (editing)
            return StartMenu.findApps(query, hiddenOnly ? StartMenu.hiddenApps : StartMenu.visibleApps);
        const all = StartMenu.options.alphabetical ? StartMenu.visibleApps.map(row => row.app) : Apps.ranked;
        if (!showGrid) return all;
        const above = new Set(shortcuts.map(app => app.id));
        return all.filter(app => app && !above.has(app.id));
    }
    readonly property var selected: inGrid && showGrid ? shortcuts[pinIndex] : results[browser.currentIndex]
    readonly property bool ordering: editing && inGrid && showGrid && !!selected && !suggest
    readonly property int maxRows: Math.max(1, Math.min(20, Config.launcher.maxShown))
    readonly property int fixedHeight: header.height + section.height + (showGrid ? tiles.height + Tokens.spacing.small : 0)
    readonly property int fitting: Math.floor((availableHeight - fixedHeight + browser.spacing) / (rowHeight + browser.spacing))
    implicitHeight: Math.min(availableHeight, fixedHeight + (rowHeight + browser.spacing) *
                             Math.max(1, Math.min(maxRows, fitting, results.length)) - browser.spacing)

    function caption(app) {
        if (!app) return "";
        if (app.name === "Ajustes de Aetheris") return "Ajustes";
        return ({"caelestia-ajustes": "Ajustes", "thunar": "Archivos", "brave-browser": "Brave", "brave-origin": "Brave"})[app.id] || app.name;
    }
    clip: true

    function focusSearch() { if (screenState?.launcher) search.forceActiveFocus(); }
    function edit(value) {
        hiddenOnly = false;
        inGrid = false;
        search.clear();
        focusSearch();
        editRequested(value);
    }
    function selectPin(index) {
        if (!showGrid) return;
        pinIndex = Math.max(0, Math.min(shortcuts.length-1, index));
        page = Math.floor(pinIndex / capacity);
        inGrid = true;
        focusSearch();
    }
    function movePin(delta) {
        if (!ordering || !StartMenu.movePin(selected, shortcuts[pinIndex + delta])) return;
        selectPin(pinIndex + delta);
    }
    function handlePin(app) {
        const wasPinned = StartMenu.isPinned(app);
        if (!StartMenu.togglePin(app)) return;
        if (editing && !wasPinned) {
            const index = shortcuts.indexOf(app);
            if (index >= 0) { page = Math.floor(index / capacity); pinIndex = index; }
        }
        focusSearch();
    }
    function toggleHidden(app) {
        StartMenu.toggleHidden(app);
        focusSearch();
    }
    function activate(app) {
        if (!screenState?.launcher || !app?.id) return;
        if (editing) {
            if (hiddenOnly) toggleHidden(app);
            else handlePin(app);
            return;
        }
        if (!StartMenu.isHidden(app)) {
            Apps.launch(app);
            screenState.launcher = false;
        }
    }
    function accept() {
        if (ordering) { inGrid = false; return; }
        activate(selected);
    }
    function step(direction) {
        if (inGrid && showGrid) {
            const next = pinIndex + direction * columns;
            if (next >= 0 && next < shortcuts.length) selectPin(next);
            else if (results.length) {
                inGrid = false;
                browser.currentIndex = direction > 0 ? 0 : results.length-1;
            }
        } else if (showGrid && (results.length === 0 || (direction < 0 && browser.currentIndex <= 0) || (direction > 0 && browser.currentIndex === results.length - 1))) {
            selectPin(direction < 0 ? Math.max(0, (Math.min((page+1)*capacity,shortcuts.length)-1) - (Math.min(capacity,entries.length)-1)%columns) : page*capacity);
        } else if (direction > 0) browser.incrementCurrentIndex();
        else browser.decrementCurrentIndex();
    }
    function horizontal(direction, reorder) {
        if (!showGrid || (!inGrid && !reorder)) return false;
        if (reorder) {
            if (!ordering) return false;
            movePin(direction);
        } else selectPin(pinIndex + direction);
        return true;
    }
    onQueryChanged: { inGrid = false; if (browser) browser.currentIndex = results.length ? 0 : -1; }
    onShowGridChanged: {
        if (!showGrid) inGrid = false;
        else if (!editing) inGrid = true;
    }
    onPageCountChanged: page = Math.min(page,pageCount-1)
    onCapacityChanged: page = Math.floor(Math.max(0,pinIndex) / capacity)
    onShortcutsChanged: {
        pinIndex = Math.max(0, Math.min(pinIndex, shortcuts.length-1));
        if (inGrid) page = Math.floor(pinIndex/capacity);
    }
    onEditingChanged: if (!editing) hiddenOnly = false
    function resume() {
        page = 0;
        pinIndex = 0;
        inGrid = !editing && showGrid;
        browser.currentIndex = results.length ? 0 : -1;
        browser.positionViewAtBeginning();
    }
    Component.onCompleted: resume()
    onResultsChanged: {
        if (browser) {
            browser.currentIndex = results.length ? Math.max(0, Math.min(browser.currentIndex, results.length-1)) : -1;
            if (browser.currentIndex === 0) browser.positionViewAtBeginning();
        }
    }

    component Tool: IconButton {
        required property string hint
        type: IconButton.Text
        isRound: true
        padding: Tokens.padding.small
        font: Tokens.font.icon.small
        Accessible.name: hint
        Accessible.role: Accessible.Button
        Accessible.onPressAction: if (visible && !disabled && enabled) clicked()
        QQC.ToolTip.text: hint
        QQC.ToolTip.delay: 360
        QQC.ToolTip.visible: hovered && !!root.screenState?.launcher
    }
    component Caption: StyledText {
        Layout.fillWidth: true
        Layout.leftMargin: Tokens.padding.small
        color: Colours.palette.m3onSurfaceVariant
        font: Tokens.font.label.large
        elide: Text.ElideRight
    }
    component AppIcon: Item {
        required property var app
        required property int extent
        implicitWidth: extent
        implicitHeight: extent
        IconImage {
            id: image
            anchors.centerIn: parent
            implicitSize: parent.extent
            asynchronous: true
            source: Icons.entryIcon(parent.app)
        }
        MaterialIcon {
            anchors.centerIn: parent
            text: "apps"
            visible: image.status === Image.Error || !image.source.toString()
            color: Colours.palette.m3primary
            fontStyle: Tokens.font.icon.large
        }
    }

    RowLayout {
        id: header
        width: root.width
        height: Math.max(40,implicitHeight) + Tokens.spacing.small
        spacing: Tokens.spacing.extraSmall
        Caption {
            text: root.hiddenOnly ? "Ocultas" : root.suggest ? "Sugerencias" : StartMenu.pins.length ? "Ancladas" : root.editing ? "Anclar aplicaciones" : "Inicio"
        }
        Tool {
            visible: root.ordering
            icon: "arrow_back"
            hint: "Mover a la izquierda · Ctrl + ←"
            disabled: root.pinIndex <= 0 || StartMenu.managed(StartMenu.favourites, root.selected) || StartMenu.managed(StartMenu.favourites,root.shortcuts[root.pinIndex-1])
            onClicked: root.movePin(-1)
        }
        Tool {
            visible: root.ordering
            objectName: "startMoveNext"
            icon: "arrow_forward"
            hint: "Mover a la derecha · Ctrl + →"
            disabled: root.pinIndex >= root.shortcuts.length-1 || StartMenu.managed(StartMenu.favourites, root.selected) || StartMenu.managed(StartMenu.favourites, root.shortcuts[root.pinIndex+1])
            onClicked: root.movePin(1)
        }
        Tool {
            visible: root.showGrid && root.pageCount > 1
            icon: "chevron_left"
            hint: "Página anterior"
            disabled: !root.page
            onClicked: root.selectPin((root.page-1)*root.capacity)
        }
        StyledText {
            visible: root.showGrid && root.pageCount > 1
            text: (root.page+1) + " / " + root.pageCount
            font: Tokens.font.label.small
            color: Colours.palette.m3onSurfaceVariant
        }
        Tool {
            visible: root.showGrid && root.pageCount > 1
            icon: "chevron_right"
            hint: "Página siguiente"
            disabled: root.page >= root.pageCount-1
            onClicked: root.selectPin((root.page+1)*root.capacity)
        }
        TextButton {
            objectName: "startEdit"
            type: TextButton.Tonal
            isRound: true
            text: root.editing ? "Listo" : root.suggest ? "Anclar" : "Editar"
            Accessible.name: root.editing ? "Terminar edición" : "Editar accesos de Inicio"
            Accessible.role: Accessible.Button
            Accessible.onPressAction: clicked()
            onClicked: root.edit(!root.editing)
        }
        Tool {
            visible: !root.editing
            objectName: "startSettings"
            icon: "tune"
            hint: "Personalizar Inicio"
            onClicked: {
                if (!root.screenState?.launcher) return;
                const screen = root.screenState.modelData;
                root.screenState.launcher = false;
                Settings.WindowFactory.create(null, {initialPage: 7, initialSubPage: 3, screen});
            }
        }
    }
    GridLayout {
        id: tiles
        visible: root.showGrid
        anchors.top: header.bottom
        width: root.width
        columns: root.columns
        columnSpacing: Tokens.spacing.small
        rowSpacing: Tokens.spacing.small
        height: root.tileHeight * (root.shortcuts.length > columns && root.rows === 2 ? 2 : 1) + (root.shortcuts.length > columns && root.rows === 2 ? rowSpacing : 0)
        Repeater {
            model: root.showGrid ? root.capacity : 0
            Item {
                id: slot
                required property int index
                readonly property var app: root.entries[index] ?? null
                readonly property int position: root.page * root.capacity + index
                readonly property bool selected: root.inGrid && slot.position === root.pinIndex
                visible: index < root.columns || root.shortcuts.length > root.columns
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.preferredHeight: root.tileHeight
                StyledRect {
                    id: tile
                    objectName: "startTile" + slot.index
                    visible: !!slot.app
                    anchors.fill: parent
                    color: slot.selected ? Colours.palette.m3secondaryContainer : Colours.tPalette.m3surfaceContainerHigh
                    radius: Tokens.rounding.large
                    Accessible.role: Accessible.Button
                    Accessible.name: slot.app?.name ?? ""
                    Accessible.selected: slot.selected
                    Accessible.onPressAction: if (root.editing) root.selectPin(slot.position); else root.activate(slot.app)
                    border.width: slot.selected && root.editing ? 2 : 0
                    border.color: Colours.palette.m3primary
                    StateLayer {
                        id: surface
                        radius: tile.radius
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: event => {
                            if (event.button === Qt.RightButton && !root.editing) root.handlePin(slot.app);
                            else if (root.editing) root.selectPin(slot.position);
                            else root.activate(slot.app);
                        }
                    }
                    Column {
                        anchors.centerIn: parent
                        width: parent.width - Tokens.padding.small
                        spacing: Tokens.spacing.extraSmall
                        AppIcon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            app: slot.app
                            extent: 34
                            scale: surface.pressed ? .93 : surface.containsMouse ? 1.06 : 1
                            Behavior on scale { Anim { type: Anim.FastSpatial } }
                        }
                        StyledText {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: root.caption(slot.app)
                            font: Tokens.font.label.medium
                            color: slot.selected ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurface
                        }
                    }
                    Tool {
                        visible: root.editing
                        anchors.right: parent.right
                        anchors.top: parent.top
                        padding: Tokens.padding.extraSmall
                        objectName: "startUnpin"
                        icon: "remove_circle"
                        disabled: StartMenu.managed(StartMenu.favourites, slot.app)
                        hint: disabled ? "Anclada por una regla" : "Quitar de Inicio"
                        onClicked: root.handlePin(slot.app)
                    }
                    QQC.ToolTip.visible: surface.containsMouse && !!root.screenState?.launcher
                    QQC.ToolTip.delay: 450
                    QQC.ToolTip.text: (slot.app?.name ?? "") + " · " + (root.editing ? "Seleccionar para mover" : root.suggest ? "Clic derecho para anclar" : "Clic derecho para desanclar")
                }
            }
        }
    }
    RowLayout {
        id: section
        width: root.width
        y: header.height + (root.showGrid ? tiles.height + Tokens.spacing.small : 0)
        height: Math.max(40,implicitHeight) + Tokens.spacing.extraSmall
        spacing: Tokens.spacing.small
        Caption {
            text: root.editing ? (root.hiddenOnly ? "Pulsa para recuperar" : "Pulsa para anclar o quitar")
                : StartMenu.options.alphabetical ? "Aplicaciones · A–Z" : "Aplicaciones por uso"
        }
        TextButton {
            visible: root.editing && (!!StartMenu.hiddenApps.length || root.hiddenOnly)
            type: TextButton.Tonal
            isRound: true
            objectName: "startHidden"
            text: root.hiddenOnly ? "Todas" : "Ocultas · " + StartMenu.hiddenApps.length
            onClicked: {
                root.hiddenOnly = !root.hiddenOnly;
                root.inGrid = false;
                root.search.clear();
                root.focusSearch();
            }
        }
        Tool {
            visible: !root.editing
            icon: StartMenu.options.alphabetical ? "history" : "sort_by_alpha"
            hint: StartMenu.options.alphabetical ? "Ordenar por uso" : "Ordenar por nombre"
            disabled: !StartMenu.writable
            onClicked: StartMenu.setOption("alphabetical", !StartMenu.options.alphabetical)
        }
    }

    ListView {
        id: browser
        objectName: "startLibrary"
        width: root.width
        y: section.y + section.height
        height: Math.max(0,root.height-y)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        keyNavigationWraps: !root.showGrid
        reuseItems: true
        cacheBuffer: 0
        spacing: Tokens.spacing.extraSmall
        model: ScriptModel { values: root.results }
        currentIndex: 0
        highlightRangeMode: ListView.ApplyRange
        preferredHighlightBegin: 0
        preferredHighlightEnd: height
        highlightMoveDuration: Motion.ms(90)
        delegate: StyledRect {
            id: row
            required property int index
            required property DesktopEntry modelData
            readonly property bool selected: !root.inGrid && ListView.isCurrentItem
            readonly property bool pinned: StartMenu.isPinned(modelData)
            readonly property bool managed: StartMenu.managed(root.hiddenOnly ? StartMenu.hidden : StartMenu.favourites, modelData)
            width: browser.width
            height: root.rowHeight
            radius: Tokens.rounding.large
            color: selected ? Qt.alpha(Colours.palette.m3primary,.13) : "transparent"
            Accessible.role: Accessible.Button
            Accessible.name: modelData?.name ?? ""
            Accessible.selected: selected
            Accessible.onPressAction: root.activate(modelData)
            StateLayer {
                id: rowHit
                anchors.rightMargin: tools.width + Tokens.padding.small
                radius: row.radius
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: event => {
                    if (event.button === Qt.RightButton && !root.hiddenOnly) root.handlePin(row.modelData);
                    else root.activate(row.modelData);
                }
            }
            AppIcon {
                id: rowIcon
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: Tokens.padding.medium
                app: row.modelData
                extent: 32
            }
            Column {
                anchors.left: rowIcon.right
                anchors.right: tools.left
                anchors.margins: Tokens.spacing.medium
                anchors.verticalCenter: parent.verticalCenter
                StyledText {
                    width: parent.width
                    text: row.modelData?.name ?? ""
                    font: Tokens.font.body.medium
                    elide: Text.ElideRight
                }
                StyledText {
                    width: parent.width
                    text: row.modelData?.comment || row.modelData?.genericName || ""
                    visible: !!text && StartMenu.options.descriptions
                    font: Tokens.font.body.small
                    color: Colours.palette.m3onSurfaceVariant
                    elide: Text.ElideRight
                }
            }
            Row {
                id: tools
                anchors.right: parent.right
                anchors.rightMargin: Tokens.padding.small
                anchors.verticalCenter: parent.verticalCenter
                Tool {
                    visible: root.editing && !root.hiddenOnly
                    objectName: "startHide"
                    icon: "visibility_off"
                    disabled: StartMenu.managed(StartMenu.hidden, row.modelData)
                    hint: "Ocultar en Inicio · Ctrl + H"
                    onClicked: root.toggleHidden(row.modelData)
                }
                Tool {
                    id: taskPin
                    objectName: "startTaskPin"
                    readonly property bool inBar: Tasks.TaskPins.ids.includes(row.modelData?.id)
                    visible: root.editing && !root.hiddenOnly
                    icon: EdgeSettings.profile(root.screenState?.modelData).right ? "dock_to_right" : "dock_to_left"
                    label.fill: inBar ? 1 : 0
                    label.color: inBar ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                    disabled: !Tasks.TaskPins.writable || !Tasks.TaskPins.applications.has(row.modelData?.id)
                    hint: Tasks.TaskPins.issue || (inBar ? "Quitar de la barra de tareas" : "Anclar a la barra de tareas")
                    Accessible.checkable: true
                    Accessible.checked: inBar
                    onClicked: if (!disabled) Tasks.TaskPins.toggle(row.modelData.id)
                }
                Tool {
                    objectName: "startPin"
                    icon: root.hiddenOnly ? "visibility" : "push_pin"
                    label.fill: row.pinned ? 1 : 0
                    label.color: row.pinned ? Colours.palette.m3primary : Colours.palette.m3onSurfaceVariant
                    opacity: root.editing || row.selected || hovered || rowHit.containsMouse || row.pinned ? 1 : .55
                    Behavior on opacity { Anim { type: Anim.FastEffects } }
                    disabled: row.managed
                    hint: row.managed ? "Gestionada por una regla" : root.hiddenOnly ? "Volver a mostrar" : row.pinned ? "Desanclar · Ctrl + D" : "Anclar a Inicio · Ctrl + D"
                    onClicked: root.hiddenOnly ? root.toggleHidden(row.modelData) : root.handlePin(row.modelData)
                }
            }
        }
    }
    StyledText {
        anchors.centerIn: browser
        text: root.query ? "Sin coincidencias" : root.hiddenOnly ? "No hay aplicaciones ocultas" : "No hay más aplicaciones"
        visible: !root.results.length
        font: Tokens.font.body.medium
        color: Colours.palette.m3onSurfaceVariant
    }
}
