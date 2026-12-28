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
    property Item keyTabTarget: searchResultViewContainer

    onFocusChanged: () => {
        searchResultViewContainer.focus = true
    }

    function launchCurrentItem() {
        searchResultViewContainer.currentItem?.itemClicked()
    }

    contentItem: ColumnLayout {
        spacing: 0
        visible: searchResultViewContainer.count > 0

        Label {
            text: qsTr("All Apps")
            font: LauncherController.adjustFontWeight(DTK.fontManager.t6, Font.Bold)
        }

        DelegateModel {
            id: delegateSearchResultModel
            model: SearchFilterProxyModel
            delegate: IconItemDelegate {
                Accessible.id: "SearchResultView_Pane"
                width: searchResultViewContainer.cellWidth
                height: searchResultViewContainer.cellHeight
                iconSource: iconName
                onItemClicked: {
                    launchApp(desktopId)
                }
                onMenuTriggered: {
                    showContextMenu(this, model)
                    baseLayer.focus = true
                }
            }
        }

        GridViewContainer {
            Accessible.id: "SearchResultView_Pane_2"
            id: searchResultViewContainer
            objectName: "SearchResultViewContainer"
            Accessible.role: Accessible.Pane

            KeyNavigation.tab: nextKeyTabTarget
            Layout.alignment: Qt.AlignRight
            Layout.topMargin: 10
            Layout.rightMargin: 10
            Layout.preferredHeight: searchResultViewContainer.height
            Layout.preferredWidth: searchResultViewContainer.width
            interactive: true
            // Fit the grid within the available width to avoid clipping icons.
            paddingColumns: Math.max(0, Math.floor((control.width - Layout.rightMargin - cellWidth * columns) / columns))
            alwaysShowHighlighted: true

            model: delegateSearchResultModel

            activeFocusOnTab: gridViewFocus

            vScrollBar: ScrollBar {
                id: vScrollBar
                Accessible.id: "SearchResultView_ScrollBar"
                objectName: "VScrollBar"
                visible: parent.model.count > 4 * 4
                active: parent.model.count > 4 * 4
            }
        }

        Item {
            Layout.preferredWidth: 1
            Layout.fillHeight: true
        }
    }

    ColumnLayout {
        anchors.centerIn: parent
        visible: searchResultViewContainer.count <= 0
        DciIcon {
            Layout.alignment: Qt.AlignCenter
            sourceSize {
                width: 128
                height: width
            }
            name: "search_no_result"
            palette: DTK.makeIconPalette(control.palette)
            theme: DTK.toColorType(control.palette.window)
        }

        Label {
            Layout.alignment: Qt.AlignCenter
            text: qsTr("No search results")
        }
    }

    background: DebugBounding {
        Accessible.ignored: true
    }
}

