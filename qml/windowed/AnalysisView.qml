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

    property Item keyTabTarget: frequentlyUsedView.keyTabTarget
    property Item nextKeyTabTarget
    signal folderClicked(string folderId, string folderName, point triggerPosition)

    onFocusChanged: if (focus) keyTabTarget.focus = true


    FrequentlyUsedProxyModel {
        id: freqUsedModel
        sourceModel: ItemArrangementProxyModel
        recentlyInstalledModel: recentlyInstalledView.visibleModel
    }

    contentItem: Flickable {
        id: panel
        objectName: "UsagePanel"
        Accessible.id: "AnalysisView_Flickable"
        clip: true
        contentWidth: width
        contentHeight: sections.height
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        ScrollBar.vertical: ScrollBar {
            policy: ScrollBar.AsNeeded
            Accessible.id: "AnalysisView_ScrollBar"
        }

        function scrollTo(y) {
            contentY = Math.max(0, Math.min(contentHeight - height, y))
        }

        function ensureVisible(item) {
            if (!item)
                return
            const y = item.mapToItem(panel.contentItem, 0, 0).y
            if (y - sections.topPadding < contentY)
                scrollTo(y - sections.topPadding)
            else if (y + item.height > contentY + height)
                scrollTo(y + item.height - height)
        }

        onContentHeightChanged: scrollTo(contentY)

        Column {
            id: sections
            width: panel.width
            topPadding: 4
            spacing: -Helper.frequentlyUsed.cellPaddingRows / 2

            FrequentlyUsedView {
                Accessible.id: "AnalysisView_Pane"
                id: frequentlyUsedView
                objectName: "FrequentlyUsedView"
                width: parent.width
                model: freqUsedModel
                maxCount: recentlyInstalledView.count > 0 ? 12 : 16
                nextKeyTabTarget: recentlyInstalledView.count > 0 ? recentlyInstalledView.keyTabTarget : control.nextKeyTabTarget
                onFolderClicked: (folderId, name, point) => control.folderClicked(folderId, name, mapToItem(control, point))
                onRevealItem: item => panel.ensureVisible(item)
            }

            RecentlyInstalledView {
                Accessible.id: "AnalysisView_Pane_3"
                id: recentlyInstalledView
                objectName: "RecentlyInstalledView"
                Accessible.role: Accessible.Pane
                width: parent.width
                model: RecentlyInstalledProxyModel { sourceModel: AppsModel }
                visible: count > 0
                nextKeyTabTarget: control.nextKeyTabTarget
                onRevealItem: item => panel.ensureVisible(item)
            }
        }
    }

    // Leave Recently Installed outside the drop area so Qt shows the forbidden cursor.
    DropArea {
        id: pinDrop
        anchors.fill: panel
        anchors.bottomMargin: recentlyInstalledView.visible
            ? Math.max(0, panel.contentY + panel.height - recentlyInstalledView.y) : 0
        keys: [Helper.frequentlyUsed.pinMimeType]
        property point pointer
        property int direction: 0

        function track(event) {
            pointer = Qt.point(event.x, event.y)
            //36像素，标识上下边缘区域，用于滚动面板
            direction = event.y < 36 ? -1 : event.y > panel.height - 36 ? 1 : 0
            frequentlyUsedView.highlightPin(mapToItem(frequentlyUsedView, pointer))
        }

        function clearTarget() {
            direction = 0
            frequentlyUsedView.clearPinPreview()
        }

        onEntered: drag => track(drag)
        onPositionChanged: drag => track(drag)
        onExited: clearTarget()
        onDropped: drop => {
            track(drop)
            const id = drop.getDataAsString(Helper.frequentlyUsed.pinMimeType)
            if (frequentlyUsedView.dropPin(id))
                drop.acceptProposedAction()
            clearTarget()
        }

        Timer {
            interval: 20
            repeat: true
            running: pinDrop.containsDrag && pinDrop.direction !== 0
            onTriggered: {
                panel.scrollTo(panel.contentY + pinDrop.direction * 8)
                frequentlyUsedView.highlightPin(pinDrop.mapToItem(frequentlyUsedView, pinDrop.pointer))
            }
        }
    }

    Connections {
        target: LauncherController
        function onVisibleChanged() {
            if (!LauncherController.visible) {
                panel.scrollTo(0)
                pinDrop.clearTarget()
            }
        }
    }
}
