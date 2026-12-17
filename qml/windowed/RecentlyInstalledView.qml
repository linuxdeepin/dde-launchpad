// SPDX-FileCopyrightText: 2024 - 2026 UnionTech Software Technology Co., Ltd.
//
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick 2.15
import QtQuick.Layouts 1.15
import QtQuick.Controls 2.15
import org.deepin.dtk 1.0

import org.deepin.launchpad 1.0
import org.deepin.launchpad.models 1.0
import "."

Control {
    id: control

    property Item nextKeyTabTarget
    property Item keyTabTarget: recentlyInstalledViewContainer

    readonly property int count: recentlyInstalledViewContainer.count
    signal revealItem(Item item)
    readonly property alias visibleModel: limitCountModel
    property alias model: limitCountModel.sourceModel

    onFocusChanged: () => {
        recentlyInstalledViewContainer.focus = true
    }

    contentItem: ColumnLayout {
        spacing: 0
        Label {
            text: qsTr("Recently Installed")
            font: LauncherController.adjustFontWeight(DTK.fontManager.t6, Font.Bold)
        }

        GridViewContainer {
            Accessible.id: "RecentlyInstalledView_Pane"
            id: recentlyInstalledViewContainer
            objectName: "RecentlyInstalledViewContainer"
            Accessible.role: Accessible.Pane

            KeyNavigation.tab: nextKeyTabTarget
            Layout.alignment: Qt.AlignLeft
            paddingColumns: Math.max(0, Math.floor((control.width - cellWidth * columns) / columns))
            onActiveFocusChanged: if (activeFocus) control.revealItem(currentItem)
            Layout.preferredHeight: recentlyInstalledViewContainer.height
            Layout.preferredWidth: recentlyInstalledViewContainer.width
            Layout.topMargin: 6

            model: CountLimitProxyModel {
                id: limitCountModel
                maxRowCount: 4
            }

            delegate: IconItemDelegate {
                Accessible.id: "RecentlyInstalledView_Pane_2"
                iconSource: iconName
                width: recentlyInstalledViewContainer.cellWidth
                height: recentlyInstalledViewContainer.cellHeight
                // 当文件夹打开时禁用拖拽功能
                dndEnabled: !folderGridViewPopup.visible
                Drag.mimeData: Helper.generateDragMimeData(model.desktopId, true)
                onItemClicked: {
                    launchApp(desktopId)
                }
                onMenuTriggered: {
                    showContextMenu(this, model, { isRecentItem: true })
                    baseLayer.focus = true
                }
            }
            activeFocusOnTab: visible && gridViewFocus
        }
    }

    background: DebugBounding {
        Accessible.ignored: true
    }
}

