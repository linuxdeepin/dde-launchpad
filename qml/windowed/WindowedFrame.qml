// SPDX-FileCopyrightText: 2023-2026 UnionTech Software Technology Co., Ltd.
//
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick 2.15
import QtQml.Models 2.15
import QtQuick.Layouts 1.15
import QtQuick.Controls 2.15
import QtQuick.Window 2.15
import org.deepin.dtk 1.0

import org.deepin.launchpad 1.0
import org.deepin.launchpad.models 1.0
import "."

InputEventItem {
    id: baseLayer
    objectName: "WindowedFrame-BaseLayer"
    inputMethodSource: bottomBar.searchEdit

    visible: true
    focus: true

    Window.onActiveChanged: {
        if (Window.active)
            baseLayer.forceActiveFocus()
    }

    KeyNavigation.tab: appGridLoader.item

    Shortcut {
        context: Qt.ApplicationShortcut
        sequences: [StandardKey.HelpContents, "F1"]
        onActivated: LauncherController.showHelp()
        onActivatedAmbiguously: LauncherController.showHelp()
    }

    function getHorizontalCoordinatesOfSideBar()
    {
        return sideBar.x + sideBar.width / 2
    }

    MouseArea {
        anchors.fill: parent
        onClicked: () => {
            baseLayer.focus = true
        }
    }

    // ----------- Drag and Drop related functions START -----------
    Label {
        property string currentlyDraggedId
        property string currentlyDraggedIconName

        property bool mergeAnimPending: false
        property string mergeAnimTargetIcon: ""
        property string mergeAnimTargetIcon2: ""
        property real mergeAnimStartX: 0
        property real mergeAnimStartY: 0

        property real mergeSize: 0

        id: dndItem
        visible: DebugHelper.qtDebugEnabled
        text: "DnD DEBUG"

        property Item gridDragSource

        // QDrag runs a nested event loop. The grid may replace its delegates
        // while it runs, so start the drag from the frame after mouse delivery.
        function startGridDrag() {
            if (!gridDragSource || !gridDragSource.dragging)
                return
            Drag.mimeData = gridDragSource.Drag.mimeData
            Drag.imageSource = gridDragSource.Drag.imageSource
            Drag.hotSpot = gridDragSource.Drag.hotSpot
            Drag.dragType = Drag.Automatic
            Drag.active = true
        }

        Drag.onActiveChanged: {
            if (Drag.active) {
                text = "Dragging " + currentlyDraggedId
            } else {
                gridDragSource = null
                currentlyDraggedId = ""
                currentlyDraggedIconName = ""
            }
        }
    }

    function dropOnItem(dragId, dropId, op) {
        dndItem.text = "drag " + dragId + " onto " + dropId + " with " + op
        ItemArrangementProxyModel.commitDndOperation(dragId, dropId, op)
    }

    function dropOnPage(dragId, dropFolderId, pageNumber) {
        dndItem.text = "drag " + dragId + " into " + dropFolderId + " at page " + pageNumber
        ItemArrangementProxyModel.commitDndOperation(dragId, dropFolderId, ItemArrangementProxyModel.DndJoin, pageNumber)
    }
    // ----------- Drag and Drop related functions  END  -----------

    SideBar {
        Accessible.id: "WindowedFrame_Pane"
        id: sideBar
        objectName: "SideBar"
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.topMargin: 10
        anchors.leftMargin: 10
        nextKeyTabTarget: bottomBar.keyTabTarget
    }

    Control {
        id: rowLineControl
        width: Helper.windowed.splitLineWidth
        anchors.left: sideBar.right
        anchors.top: baseLayer.top
        anchors.bottom: bottomBar.top
        anchors.leftMargin: 10

        property Palette backgroundColor: Palette {
            normal {
                common: Qt.rgba(0, 0, 0, 0.05)
                crystal: Qt.rgba(0, 0, 0, 0.05)
            }
            normalDark {
                common: Qt.rgba(1, 1, 1, 0.05)
                crystal: Qt.rgba(1, 1, 1, 0.05)
            }
        }

        contentItem: Rectangle {
            color: rowLineControl.ColorSelector.backgroundColor
        }
    }

    RowLayout {
        id: appArea
        anchors.left: sideBar.right
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.bottom: bottomBar.top
        anchors.topMargin: 10
        anchors.leftMargin: 10
        anchors.rightMargin: 1
        spacing: 0
        Behavior on opacity {
            NumberAnimation { duration: 200; easing.type: Easing.OutQuad }
                Accessible.id: "WindowedFrame_List"
        }
        AppList {
            Accessible.id: "WindowedFrame_List_2"
            id: appList
            objectName: "AppList"
            Accessible.role: Accessible.Pane
            Layout.preferredWidth: 220
            Layout.fillHeight: true
            nextKeyTabTarget: sideBar.keyTabTarget
        }

        Loader {
            id: appGridLoader
            property Item keyTabTarget: appGridLoader.item.keyTabTarget
            Component {
                id: analysisViewCom
                AnalysisView {
                    Accessible.id: "WindowedFrame_Pane_2"
                    objectName: "Component_AnalysisView"
                    onFolderClicked: (id, name, point) => baseLayer.openFolder(id, name, mapToItem(baseLayer, point))
                    nextKeyTabTarget: appList.keyTabTarget
                }
            }
            Component {
                id: searchResultViewCom
                SearchResultView {
                    Accessible.id: "WindowedFrame_Pane_6"
                    objectName: "Component_SearchResultView"
                    Accessible.role: Accessible.Pane
                    nextKeyTabTarget: appList.keyTabTarget
                }
            }
            Layout.fillHeight: true
            Layout.fillWidth: true
            Layout.preferredWidth: 365
            Layout.alignment: Qt.AlignTop
            Layout.leftMargin: 10
            Layout.rightMargin: 0
            sourceComponent: bottomBar.searchEdit.text === "" ? analysisViewCom
                : searchResultViewCom
        }
    }

    BottomBar {
        Accessible.id: "WindowedFrame_Pane_5"
        id: bottomBar
        objectName: "BottomBar"
        Accessible.role: Accessible.ToolBar
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        nextKeyTabTarget: appGridLoader.keyTabTarget
    }

    Control {
        id: columnLineControl
        height: Helper.windowed.splitLineWidth
        anchors.left: baseLayer.left
        anchors.right: baseLayer.right
        anchors.bottom: bottomBar.top

        property Palette backgroundColor: Palette {
            normal {
                common: Qt.rgba(0, 0, 0, 0.05)
                crystal: Qt.rgba(0, 0, 0, 0.05)
            }
            normalDark {
                common: Qt.rgba(1, 1, 1, 0.05)
                crystal: Qt.rgba(1, 1, 1, 0.05)
            }
        }

        contentItem: Rectangle {
            color: columnLineControl.ColorSelector.backgroundColor
        }
    }

    FolderGridViewPopup {
        id: folderGridViewPopup
        objectName: "FolderGridViewPopup_2"
        // 物理像素对齐，确保在各种缩放比例下边缘都能对齐到整数物理像素
        width: Math.round(370 * Screen.devicePixelRatio) / Screen.devicePixelRatio
        height: Math.round(330 * Screen.devicePixelRatio) / Screen.devicePixelRatio
        folderNameFont: LauncherController.adjustFontWeight(DTK.fontManager.t6, Font.Bold)
        centerPosition: Qt.point(curPointX, curPointY)

        readonly property int animationDuration: 200
        property int startPointX: 0
        property int startPointY: 0
        readonly property point endPoint: Qt.point(parent.width / 2, parent.height / 2)
        property int curPointX: 0
        property int curPointY: 0

        onVisibleChanged: function (visible) {
            if (!visible) {
                appArea.opacity = 1
            }
        }

        enter: Transition {
            ParallelAnimation {
                NumberAnimation {
                    duration: folderGridViewPopup.animationDuration
                    properties: "scale"
                    easing.type: Easing.OutQuad
                    from: 0.1
                    to: 1
                }
                NumberAnimation {
                    duration: folderGridViewPopup.animationDuration
                    properties: "curPointX"
                    easing.type: Easing.OutQuad
                    from: folderGridViewPopup.startPointX
                    to: folderGridViewPopup.endPoint.x
                }
                NumberAnimation {
                    duration: folderGridViewPopup.animationDuration
                    properties: "curPointY"
                    easing.type: Easing.OutQuad
                    from: folderGridViewPopup.startPointY
                    to: folderGridViewPopup.endPoint.y
                }
            }
        }

        exit: Transition {
            ParallelAnimation {
                NumberAnimation {
                    duration: folderGridViewPopup.animationDuration
                    properties: "scale"
                    easing.type: Easing.InQuad
                    from: 1
                    to: 0.1
                }
                NumberAnimation {
                    duration: folderGridViewPopup.animationDuration
                    properties: "curPointX"
                    easing.type: Easing.InQuad
                    to: folderGridViewPopup.startPointX
                    from: folderGridViewPopup.endPoint.x
                }
                NumberAnimation {
                    duration: folderGridViewPopup.animationDuration
                    properties: "curPointY"
                    easing.type: Easing.InQuad
                    to: folderGridViewPopup.startPointY
                    from: folderGridViewPopup.endPoint.y
                }
            }
        }
    }

    Keys.forwardTo: [bottomBar.searchEdit]
    Keys.onPressed: function (event) {
        if (bottomBar.searchEdit.focus === true || baseLayer.focus === true) {
            // the SearchEdit will catch the key event first, and events that it won't accept will then got here
            switch (event.key) {
            case Qt.Key_Up:
            case Qt.Key_Down:
                appGridLoader.item.forceActiveFocus()
                return;
            case Qt.Key_Enter:
            case Qt.Key_Return:
                if (bottomBar.searchEdit.text !== "") {
                    appGridLoader.item.launchCurrentItem()
                } else {
                    appGridLoader.item.forceActiveFocus()
                }
            }
        }
    }

    Keys.onEscapePressed: function (event) {
        if (!DebugHelper.avoidHideWindow) {
            LauncherController.visible = false;
        }
    }
    onInputReceived: function(text){
        if (bottomBar.searchEdit.text !== "" || bottomBar.searchEdit.focus !== true) {
            bottomBar.searchEdit.text = text
            bottomBar.searchEdit.focus = true
        }
    }

    Component.onCompleted: {
        // Since LauncherController onVisibleChanged only reset state on visible === false,
        // we also need to do it to ensure initial state also get its listview's state reset
        appList.resetViewState()
    }

    Connections {
        target: LauncherController
        function onVisibleChanged() {
            if (LauncherController.visible) {
                if (LauncherController.currentFrame !== "WindowedFrame")
                    return
                baseLayer.forceActiveFocus()
                Qt.callLater(() => {
                    if (baseLayer.Window.active && !baseLayer.activeFocus && !bottomBar.searchEdit.activeFocus) {
                        console.warn("[LaunchpadFocus] WindowedFrame: BUG_WARNING - baseLayer failed to acquire activeFocus after forceActiveFocus()!")
                    }
                })
                return
            }

            // clear searchEdit text
            bottomBar.searchEdit.text = ""
            // reset(remove) keyboard focus
            baseLayer.focus = true
            // reset scroll area position and state
            appList.resetViewState()
            folderGridViewPopup.close()
        }
    }

    function openFolder(folderId, folderName, point) {
        folderGridViewPopup.startPointX = point.x
        folderGridViewPopup.startPointY = point.y
        folderGridViewPopup.currentFolderId = Number(folderId)
        folderGridViewPopup.folderName = folderName
        folderGridViewPopup.open()
        appArea.opacity = 0.1
    }

    Connections {
        target: appList
        function onFreeSortViewFolderClicked(folderId, folderName, triggerPosition) {
            baseLayer.openFolder(folderId, folderName, baseLayer.mapFromItem(appList, triggerPosition))
        }
    }
}
