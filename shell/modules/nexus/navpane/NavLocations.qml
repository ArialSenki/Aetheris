pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Caelestia.Config
import qs.components
import qs.components.containers
import qs.services
import qs.modules.nexus

VerticalFadeFlickable {
    id: root

    required property NexusState nState

    readonly property var groups: PageRegistry.pages.map(page => page.group)
    property string query
    property bool keyboardFocus
    readonly property bool cursorActive: keyboardFocus || !!query.trim()
    property int cursor: 0
    signal chosen

    readonly property var results: PageRegistry.search(query)

    function navigate(step) {
        const pages = PageRegistry.order;
        const index = pages.indexOf(nState.currentPageIdx);
        choose(pages[(index + step + pages.length) % pages.length]);
    }
    function choose(page) {
        if (page === undefined || !PageRegistry.pages[page])
            return;
        if (nState.currentPageIdx === page) {
            nState.subPageIdxStack.length = 0;
            nState.sectionReselected();
        } else {
            nState.currentPageIdx = page;
        }
        chosen();
        Qt.callLater(ensureCurrent);
    }
    function ensureCurrent() {
        const row = list.itemAt(cursorActive ? cursor : results.indexOf(nState.currentPageIdx));
        if (!row || contentHeight < height)
            return;
        const pad = Tokens.spacing.largeIncreased;
        if (row.y < contentY + topMargin + pad)
            contentY = Math.max(-topMargin, row.y - topMargin - pad);
        else if (row.y + row.height > contentY + height - bottomMargin - pad)
            contentY = Math.min(contentHeight - height + bottomMargin, row.y + row.height - height + bottomMargin + pad);
        returnToBounds();
    }
    function move(step) {
        if (!results.length)
            return;
        cursor = (cursor + step + results.length) % results.length;
        ensureCurrent();
    }
    function accept() {
        if (results.length)
            choose(results[cursor]);
    }
    onQueryChanged: {
        cursor = query.trim() ? 0 : Math.max(0, PageRegistry.order.indexOf(nState.currentPageIdx));
        contentY = -topMargin;
        Qt.callLater(ensureCurrent);
    }
    Connections {
        target: root.nState
        function onCurrentPageIdxChanged() {
            Qt.callLater(root.ensureCurrent);
        }
    }
    // Bound the edge fades to the padding so the first and last choices stay legible.
    fadeAmount: Math.min(0.1, topMargin / Math.max(1, height))
    readonly property int groupCount: new Set(groups.filter(Boolean)).size
    readonly property int groupGap: height < 710 ? Tokens.spacing.extraSmall : Tokens.spacing.small
    readonly property int itemHeight: {
        const heading = Math.ceil(headingMetrics.height) + groupGap + Tokens.spacing.extraSmall / 2;
        const count = PageRegistry.order.length;
        const room = height - topMargin - bottomMargin - groupCount * heading - (count - 1) * content.spacing;
        return Math.max(31, Math.min(54, Math.floor(room / count)));
    }
    FontMetrics { id: headingMetrics; font: Tokens.font.label.medium }
    onHeightChanged: Qt.callLater(ensureCurrent)
    Component.onCompleted: Qt.callLater(ensureCurrent)
    topMargin: Tokens.padding.large
    bottomMargin: Tokens.padding.large
    contentHeight: content.implicitHeight

    TapHandler {
        onTapped: root.focus = true
    }

    ColumnLayout {
        id: content

        anchors.left: parent.left
        anchors.right: parent.right
        spacing: 1

        StyledText {
            Layout.fillWidth: true
            Layout.margins: Tokens.padding.medium
            visible: !root.results.length
            text: "Sin resultados. Prueba con «brillo», «wifi» o «teclado»."
            wrapMode: Text.WordWrap
            font: Tokens.font.body.small
            color: Colours.palette.m3onSurfaceVariant
        }
        Repeater {
            id: list

            model: root.results

            ColumnLayout {
                id: item
                spacing: 0

                required property int modelData
                readonly property var page: PageRegistry.pages[modelData]
                readonly property bool waiting: modelData === 12 && Maintenance.job.status === "question"
                readonly property string title: waiting ? "Confirmar cambios" : page.label
                required property int index

                readonly property bool isCurrentPage: root.cursorActive ? index === root.cursor : modelData === root.nState.currentPageIdx
                readonly property bool isCategoryStart: index === 0 || (!root.query.trim() && root.groups[root.results[index - 1]] !== root.groups[modelData])

                Layout.fillWidth: true
                Layout.topMargin: index !== 0 && isCategoryStart ? root.groupGap : 0
                StyledText {
                    visible: item.isCategoryStart && !!text && !root.query.trim()
                    text: root.groups[item.modelData]
                    color: Colours.palette.m3primary
                    font: Tokens.font.label.medium
                    Layout.leftMargin: Tokens.padding.medium
                    Layout.bottomMargin: Tokens.spacing.extraSmall / 2
                }
                StyledRect {
                    Layout.fillWidth: true
                    Accessible.role: Accessible.Button
                    Accessible.selected: item.modelData === root.nState.currentPageIdx
                    Accessible.name: item.title
                    Accessible.description: item.page.description
                    Accessible.onPressAction: root.choose(item.modelData)

                    implicitHeight: Math.max(root.itemHeight, labels.implicitHeight + (root.itemHeight < 35 ? 4 : Tokens.padding.extraSmall * 2))
                    color: item.isCurrentPage ? Colours.palette.m3secondaryContainer : "transparent"
                    radius: stateLayer.pressed ? Tokens.rounding.medium : height / 2
                    Behavior on radius { Anim { type: Anim.DefaultEffects } }
                    border.color: Colours.palette.m3primary
                    border.width: root.keyboardFocus && item.isCurrentPage ? 1 : 0

                    StateLayer {
                        id: stateLayer
                        radius: parent.radius
                        onClicked: root.choose(item.modelData)
                    }

                    MaterialIcon {
                        id: entryIcon
                        anchors.left: parent.left
                        anchors.leftMargin: root.width < 275 ? Tokens.padding.medium : Tokens.padding.large
                        anchors.verticalCenter: parent.verticalCenter
                        width: Tokens.padding.extraLarge
                        horizontalAlignment: Text.AlignHCenter
                        text: item.waiting ? "pending_actions" : item.page.icon
                        color: item.isCurrentPage ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurfaceVariant
                        fontStyle: Tokens.font.icon.small
                        fill: item.isCurrentPage && !item.page.noFill ? 1 : 0
                        scale: item.isCurrentPage ? 1.12 : 1
                        Behavior on scale { Anim { type: Anim.DefaultEffects } }
                    }

                    Column {
                        id: labels
                        anchors.left: entryIcon.right
                        anchors.leftMargin: Tokens.spacing.medium
                        anchors.right: parent.right
                        anchors.rightMargin: dot.visible ? Tokens.padding.large + dot.width + Tokens.spacing.medium : Tokens.padding.medium
                        anchors.verticalCenter: parent.verticalCenter

                        StyledText {
                            width: labels.width
                            text: item.title
                            color: item.isCurrentPage ? Colours.palette.m3onSecondaryContainer : Colours.palette.m3onSurface
                            font: root.width < 275 ? Tokens.font.body.small : Tokens.font.body.medium
                            elide: Text.ElideRight
                        }
                        StyledText {
                            width: labels.width
                            visible: !!root.query.trim()
                            text: item.page.description
                            color: Colours.palette.m3onSurfaceVariant
                            font: Tokens.font.label.small
                            elide: Text.ElideRight
                        }
                    }

                    StyledRect {
                        id: dot
                        anchors.right: parent.right
                        anchors.rightMargin: Tokens.padding.large
                        anchors.verticalCenter: parent.verticalCenter
                        visible: root.width >= 275
                        implicitHeight: Tokens.padding.small
                        implicitWidth: implicitHeight
                        radius: Tokens.rounding.full
                        color: Colours.palette.m3primary
                        scale: item.modelData === root.nState.currentPageIdx ? 1 : 0
                        Behavior on scale { Anim { type: Anim.DefaultEffects } }
                    }
                }
            }
        }
    }
}
