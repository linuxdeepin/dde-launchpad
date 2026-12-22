// SPDX-FileCopyrightText: 2024 - 2026 UnionTech Software Technology Co., Ltd.
//
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick 2.15
import QtQuick.Controls 2.15
import org.deepin.dtk 1.0

import org.deepin.launchpad 1.0
import org.deepin.launchpad.models 1.0
import "."

Control {
    id: control

    property Item nextKeyTabTarget
    property Item keyTabTarget: moreButton
    required property var model
    property int maxCount: 16
    property int dropIndex: -1
    property int previewIndex: -1
    readonly property int dragIndex: dndItem.gridDragSource?.pinIndex ?? -1
    readonly property int gapIndex: previewIndex >= 0 ? previewIndex : dragIndex
    signal folderClicked(string folderId, string folderName, point triggerPosition)
    signal revealItem(Item item)

    onDragIndexChanged: if (dragIndex < 0) clearPinPreview()

    //用于拖拽时，判断当前应用应该插入的位置。 -1 表示不能放置，非负整数表示插入索引
    function insertionIndex(point) {
        const x = point.x - grid.x
        const y = point.y - grid.y
        if (dragIndex < 0 || x < 0 || y < 0 || x >= grid.width || y >= grid.height)
            return -1
        const column = Math.floor(x / grid.columnStep)
        const slot = Math.floor(y / grid.rowStep) * grid.columns + column
        if (slot === gapIndex)
            return gapIndex
        if (!grid.itemAtIndex(slot)?.isPinned)
            return -1
        const before = x - column * grid.columnStep < grid.cellWidth / 2
        return slot + (before ? 0 : 1) - (slot > gapIndex ? 1 : 0)
    }

    function highlightPin(point) {
        const destination = insertionIndex(point)
        if (destination === dropIndex)
            return
        dropIndex = destination
        if (destination >= 0 && destination !== gapIndex)
            dropPreviewTimer.restart()
        else
            dropPreviewTimer.stop()
    }

    function clearPinPreview() {
        dropPreviewTimer.stop()
        dropIndex = -1
        previewIndex = -1
    }

    function dropPin(id) {
        if (dropIndex < 0 || dragIndex < 0 || id !== dndItem.gridDragSource.appId)
            return false
        const target = grid.itemAtIndex(dropIndex)
        if (!target?.isPinned)
            return false
        UsagePreferences.movePin(id, target.appId, dropIndex < dragIndex)
        return true
    }


    Timer {
        id: dropPreviewTimer
        interval: 400
        onTriggered: control.previewIndex = control.dropIndex
    }

    implicitHeight: grid.y + grid.height
    onFocusChanged: if (focus) keyTabTarget.focus = true

    Label {
        anchors.verticalCenter: moreButton.verticalCenter
        text: qsTr("Frequently Used")
        font: LauncherController.adjustFontWeight(DTK.fontManager.t6, Font.Bold)
    }

    ToolButton {
        id: moreButton
        objectName: "FrequentlyUsedMoreButton"
        anchors.right: parent.right
        anchors.rightMargin: 10
        width: 30
        height: 30
        icon.name: "more"
        icon.width: 16
        icon.height: 16
        Accessible.name: autoItem.text
        KeyNavigation.tab: grid.count ? grid : control.nextKeyTabTarget
        onActiveFocusChanged: if (activeFocus) control.revealItem(this)
        onClicked: autoMenu.popup(moreButton, Qt.point(width - autoMenu.width, height + 4))
        background: ItemBackground { button: moreButton }

        ToolTip {
            x: moreButton.width - width
            y: moreButton.height + 4
            visible: moreButton.hovered && !moreButton.pressed && !autoMenu.visible && !control.enabledTip
            delay: 500
            text: autoItem.text
        }

        Menu {
            id: autoMenu
            palette: DTK.palette
            topPadding: 4
            bottomPadding: topPadding
            width: autoItem.implicitWidth + leftPadding + rightPadding
            background: FloatingPanel {
                radius: 12
                backgroundColor: autoMenu.backgroundColor
                backgroundNoBlurColor: autoMenu.backgroundNoBlurColor
            }

            MenuItem {
                id: autoItem
                objectName: "AutoRecommend"
                Accessible.id: "FrequentlyUsedView_MenuItem"
                text: qsTr("Auto-add Recommended Apps")
                implicitWidth: Math.max(160, implicitContentWidth + leftPadding + rightPadding)
                font: DTK.fontManager.t9
                useIndicatorPadding: true
                checkable: true
                checked: UsagePreferences.autoRecommend
                onTriggered: {
                    UsagePreferences.autoRecommend = checked
                    if (checked)
                        DTK.sendMessage(control, enabledTipDelegate, { iconName: "sp_ok" }, 2500)
                }
            }
        }
    }

    property QtObject enabledTip
    readonly property bool canShowEnabledTip: visible && UsagePreferences.autoRecommend
    onCanShowEnabledTipChanged: {
        if (!canShowEnabledTip && enabledTip)
            DTK.closeMessage(enabledTip)
    }

    Component {
        id: enabledTipDelegate

        FloatingMessage {
            objectName: "AutoRecommendEnabledTip"
            Component.onCompleted: control.enabledTip = this

            contentItem: Label {
                font: DTK.fontManager.t6
                verticalAlignment: Text.AlignVCenter
                wrapMode: Text.Wrap
                text: qsTr("Enabled. Recommended apps fill any remaining spaces on the first screen.")
            }
        }
    }

    GridViewContainer {
        id: grid
        Accessible.id: "FrequentlyUsedView_Pane"
        objectName: "FrequentlyUsedViewContainer"
        Accessible.role: Accessible.Pane
        readonly property real columnStep: cellWidth + paddingColumns
        readonly property real rowStep: cellHeight + paddingRows
        y: moreButton.height + 5
        paddingColumns: Math.max(0, Math.floor((control.width - cellWidth * columns) / columns))
        rows: Math.ceil(Math.max(control.maxCount, count) / columns)
        interactive: false
        KeyNavigation.tab: control.nextKeyTabTarget
        activeFocusOnTab: gridViewFocus
        onActiveFocusChanged: if (activeFocus) control.revealItem(currentItem)
        onCurrentItemChanged: if (activeFocus) control.revealItem(currentItem)

        model: CountLimitProxyModel {
            sourceModel: control.model
            maxRowCount: Math.max(control.maxCount, UsagePreferences.pinned.length)
        }

        delegate: IconItemDelegate {
            id: app
            Accessible.id: "FrequentlyUsedView_Pane_2"
            width: grid.cellWidth
            height: grid.cellHeight
            readonly property string appId: model.desktopId
            readonly property bool isPinned: UsagePreferences.pinned.includes(appId)
            readonly property int pinIndex: isPinned ? index : -1
            readonly property int previewSlot: {
                const from = control.dragIndex
                const to = control.previewIndex
                if (from < 0 || to < 0 || pinIndex < 0)
                    return index
                if (from < index && index <= to)
                    return index - 1
                if (to <= index && index < from)
                    return index + 1
                return index
            }
            transform: Translate {
                x: (app.previewSlot % grid.columns - index % grid.columns) * grid.columnStep
                y: (Math.floor(app.previewSlot / grid.columns) - Math.floor(index / grid.columns)) * grid.rowStep
                Behavior on x { NumberAnimation { duration: 200; easing.type: Easing.OutQuad } }
                Behavior on y { NumberAnimation { duration: 200; easing.type: Easing.OutQuad } }
            }
            readonly property bool isFolder: appId.startsWith("internal/folders/")
            iconSource: isFolder ? "folder" : model.iconName
            pinnedBadge: isPinned && UsagePreferences.autoRecommend
            dndEnabled: !folderGridViewPopup.visible
            Drag.mimeData: {
                const mime = Helper.generateDragMimeData(appId, true)
                if (isPinned)
                    mime[Helper.frequentlyUsed.pinMimeType] = appId
                return mime
            }
            onMenuTriggered: {
                showContextMenu(this, model, { isFrequentlyUsedItem: true })
                baseLayer.focus = true
            }
            onItemClicked: {
                if (isFolder)
                    control.folderClicked(appId.substring("internal/folders/".length), text, mapToItem(control, width / 2, height / 2))
                else
                    launchApp(appId)
            }
        }
    }

    Column {
        visible: grid.count === 0
        anchors.centerIn: grid
        width: control.width - 24
        spacing: 8
        DciIcon {
            anchors.horizontalCenter: parent.horizontalCenter
            name: "picture_fixed"
            sourceSize: Qt.size(128, 128)
            palette: DTK.makeIconPalette(control.palette)
            theme: DTK.toColorType(control.palette.window)
        }
        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: qsTr("Pin apps from the app list to Frequently Used")
        }
    }
}
