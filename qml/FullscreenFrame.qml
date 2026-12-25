// SPDX-FileCopyrightText: 2023-2026 UnionTech Software Technology Co., Ltd.
//
// SPDX-License-Identifier: GPL-3.0-or-later

//import QtCore
import QtQml.Models 2.15
import QtQuick 2.15
import QtQuick.Layouts 1.15
import QtQuick.Controls 2.15
import QtQuick.Window 2.15
import org.deepin.dtk 1.0
import org.deepin.ds 1.0

import org.deepin.launchpad 1.0
import org.deepin.launchpad.models 1.0
import 'windowed' as WindowedLaunchpad

InputEventItem {
    anchors.fill: parent
    objectName: "FullscreenFrame-InputEventItem"
    inputMethodSource: searchEdit

    property Palette appTextColor: Palette {
        normal {
            common: Qt.rgba(0, 0, 0, 1)
            crystal: Qt.rgba(1, 1, 1, 1)
        }
        normalDark {
            common: Qt.rgba(1, 1, 1, 0.7)
            crystal: Qt.rgba(1, 1, 1, 0.7)
        }
    }

    // ----------- Drag and Drop related functions START -----------
    Label {
        property string currentlyDraggedId
        property string currentlyDraggedIconName

        property bool mergeAnimPending: false
        //被拖拽图标
        property string mergeAnimTargetIcon: ""
        //放下的图标或文件夹
        property string mergeAnimTargetIcon2: ""
        // 鼠标松手位置（窗口坐标）
        property real mergeAnimStartX: 0
        property real mergeAnimStartY: 0

        property real mergeSize: 0
        signal dragEnded()

        id: dndItem
        visible: DebugHelper.qtDebugEnabled
        text: "DnD DEBUG"

        Drag.onActiveChanged: {
            if (Drag.active) {
                text = "Dragging " + currentlyDraggedId
            } else {
                currentlyDraggedId = ""
                currentlyDraggedIconName = ""
                dragEnded()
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

    Control {
        Accessible.id: "FullscreenFrame_Control"
        id: baseLayer
        visible: true
        anchors.fill: parent
        focus: true
        objectName: "FullscreenFrame-BaseLayer"

        Window.onActiveChanged: {
            if (Window.active)
                baseLayer.forceActiveFocus()
        }
        
        property real iconScaleFactor: DesktopIntegration.iconScaleFactor
        
        Behavior on iconScaleFactor {
            NumberAnimation {
                duration: 200
                easing.type: Easing.OutQuad
            }
        }

        Shortcut {
            context: Qt.ApplicationShortcut
            sequences: [StandardKey.HelpContents, "F1"]
            onActivated: LauncherController.showHelp()
            onActivatedAmbiguously: LauncherController.showHelp()
        }

        Shortcut {
            context: Qt.ApplicationShortcut
            sequences: ["Ctrl++", "Ctrl+="]
            onActivated: baseLayer.increaseIconScale()
        }

        Shortcut {
            context: Qt.ApplicationShortcut
            sequences: ["Ctrl+-"]
            onActivated: baseLayer.decreaseIconScale()
        }

        readonly property bool isHorizontalDock: DesktopIntegration.dockPosition === Qt.UpArrow || DesktopIntegration.dockPosition === Qt.DownArrow
        readonly property int dockSpacing: {
            var dock = DS.applet("org.deepin.ds.dock")
            return isHorizontalDock ? dock.rootObject.height : dock.rootObject.width 
        }
        leftPadding: (DesktopIntegration.dockPosition === Qt.LeftArrow ? dockSpacing : 0)
        rightPadding: (DesktopIntegration.dockPosition === Qt.RightArrow ? dockSpacing : 0)
        topPadding: (DesktopIntegration.dockPosition === Qt.UpArrow ? dockSpacing : 0) + 20
        bottomPadding: (DesktopIntegration.dockPosition === Qt.DownArrow ? dockSpacing : 0) + 20

        property Palette textColor: appTextColor
        palette.windowText: ColorSelector.textColor

        function increaseIconScale() {
            if (DesktopIntegration.iconScaleFactor < 1.0) {
                DesktopIntegration.iconScaleFactor = Math.min(DesktopIntegration.iconScaleFactor + 0.1, 1.0)
            }
        }

        function decreaseIconScale() {
            if (DesktopIntegration.iconScaleFactor > 0.5) {
                DesktopIntegration.iconScaleFactor = Math.max(DesktopIntegration.iconScaleFactor - 0.1, 0.5)
            }
        }

        function focusCurrentPage() {
            if (searchEdit.text !== "" || folderGridViewPopup.opened) {
                listviewPage.focus = true
                return
            }
            let page = pageArea.currentPageSource()
            if (page && page.visible && page.gridView) {
                page.gridView.forceActiveFocus()
            } else {
                listviewPage.focus = true
            }
        }

        function ensureCurrentPageFocus() {
            if (!LauncherController.visible || folderGridViewPopup.opened
                    || searchEdit.text !== "" || searchEdit.activeFocus
                    || !listviewPage.visible) {
                return
            }
            let page = pageArea.currentPageSource()
            if (page && page.visible && page.gridView)
                page.gridView.forceActiveFocus()
        }

        function tryToRemoveEmptyPage() {
            ItemArrangementProxyModel.removeEmptyPage()
        }

        DropArea {
            id: dropArea
            property int pageIntent: 0
            readonly property real paddingColumns: 0.5
            readonly property int horizontalPadding:  searchResultGridViewContainer.cellWidth * paddingColumns
            anchors.fill: parent
            z: -1

            property bool createdEmptyPage: false
            function checkDragMove() {
                if (drag.x < horizontalPadding) {
                    pageIntent = -1
                } else if (drag.x > (width - searchResultGridViewContainer.cellWidth)) {
                    let isLastPage = listviewPage.currentIndex === listviewPage.count - 1
                    if (isLastPage && dropArea.createdEmptyPage) {
                        return
                    }
                    pageIntent = 1
                } else {
                    pageIntent = 0
                }
            }

            keys: ["text/x-dde-launcher-dnd-desktopId"]
            onEntered: {
                if (folderGridViewPopup.opened) {
                    folderGridViewPopup.close()
                }
            }
            onPositionChanged: {
                checkDragMove()
            }
            onDropped: (drop) => {
                           // drop over the left or right boundary of the page, do nothing
                           if (pageIntent !== 0) {
                               pageIntent = 0
                               return
                           }
                           // drop into current page
                           let dragId = drop.getDataAsString("text/x-dde-launcher-dnd-desktopId")
                           dropOnPage(dragId, "internal/folders/0", listviewPage.currentIndex)
                           pageIntent = 0
                       }
            onExited: {
                pageIntent = 0
            }
            onPageIntentChanged: {
                if (pageIntent !== 0) {
                    dndMovePageTimer.restart()
                } else {
                    dndMovePageTimer.stop()
                }
            }

            Timer {
                id: dndMovePageTimer
                interval: 1000
                onTriggered: {
                    if (parent.pageIntent > 0) {
                        let isLastPage = listviewPage.currentIndex === listviewPage.count - 1
                        if (isLastPage && !dropArea.createdEmptyPage) {
                            let newPageIndex = ItemArrangementProxyModel.creatEmptyPage()
                            dropArea.createdEmptyPage = true
                            listviewPage.setCurrentIndex(newPageIndex)
                            parent.pageIntent = 0
                            return
                        } else {
                            incrementPageIndex(listviewPage)
                        }
                    } else if (parent.pageIntent < 0) {
                        decrementPageIndex(listviewPage)
                    }

                    parent.pageIntent = 0
                    if (listviewPage.currentIndex !== 0) {
                        parent.checkDragMove()
                    }
                }
            }

            Connections {
                target: dndItem
                function onDragEnded() {
                    if (dropArea.createdEmptyPage) {
                        baseLayer.tryToRemoveEmptyPage()
                        dropArea.createdEmptyPage = false
                    }
                }
            }
        }

        Timer {
            id: flipPageDelay
            interval: 400
            repeat: false
        }

        background: Image {
            source: DesktopIntegration.isTreeLand() ? undefined : DesktopIntegration.backgroundUrl
            sourceSize: Qt.size(width / 3, height / 3)

            Rectangle {
                Accessible.id: "FullscreenFrame_Rectangle"
                anchors.fill: parent
                color: folderGridViewPopup.visible ? Qt.rgba(0, 0, 0, 0.6)
                                                   : DesktopIntegration.isTreeLand()
                                                       ? "transparent"
                                                       : Qt.rgba(0, 0, 0, 0.5)

                MouseArea {
                    anchors.fill: parent
                    scrollGestureEnabled: false
                    enabled: !folderGridViewPopup.visible
                    onClicked: {
                        if (!DebugHelper.avoidHideWindow) {
                            LauncherController.visible = false
                        }
                    }
                    // TODO: this might not be the correct way to handle wheel
                    onWheel: function(wheel) {
                        // Handle Ctrl+Wheel for icon scaling
                        if (wheel.modifiers & Qt.ControlModifier) {
                            let yDelta = wheel.angleDelta.y / 8
                            if (yDelta > 0) {
                                // Scroll up with Ctrl: increase icon size
                                baseLayer.increaseIconScale()
                            } else if (yDelta < 0) {
                                // Scroll down with Ctrl: decrease icon size
                                baseLayer.decreaseIconScale()
                            }
                            return
                        }
                        
                        // Normal wheel behavior: page switching
                        if (flipPageDelay.running) return
                        let xDelta = wheel.angleDelta.x / 8
                        let yDelta = wheel.angleDelta.y / 8
                        let toPage = 0; // -1 prev, +1 next, 0 don't change
                        if (yDelta !== 0) {
                            toPage = (yDelta > 0) ? -1 : 1
                        } else if (xDelta !== 0) {
                            toPage = (xDelta > 0) ? 1 : -1
                        }
                        if (toPage < 0) {
                            flipPageDelay.start()
                            if (!searchEdit.focus) { // reset keyboard focus when using mouse to flip page, but keep searchEdit focus
                                baseLayer.focus = true
                            }
                            listviewPage.changedByNonKeyboard = true
                            decrementPageIndex(listviewPage)
                        } else if (toPage > 0) {
                            flipPageDelay.start()
                            if (!searchEdit.focus) { // reset keyboard focus when using mouse to flip page, but keep searchEdit focus
                                baseLayer.focus = true
                            }
                            listviewPage.changedByNonKeyboard = true
                            incrementPageIndex(listviewPage)
                        }
                    }
                }
            }
        }

        contentItem: ColumnLayout {

            Control {
                Layout.fillWidth: true
                Layout.fillHeight: false

                leftPadding: 20
                rightPadding: 20

                contentItem: Rectangle {
                    id: fullscreenHeader
                    implicitHeight: exitFullscreenBtn.height
                    opacity: folderGridViewPopup.visible ? 0.4 : 1
                    color: "transparent"

                    ToolButton {
                        id: exitFullscreenBtn
                        objectName: "ExitFullscreenBtn"
                        Accessible.name: "Exit fullscreen"
                        anchors.right: fullscreenHeader.right
                        ColorSelector.family: Palette.CrystalColor
                        icon.name: "launcher_exit_fullscreen"
                        ToolTip.visible: hovered
                        ToolTip.delay: 500
                        ToolTip.text: qsTr("Window Mode")
                        background: WindowedLaunchpad.ItemBackground {
                            Accessible.ignored: true
                            button: exitFullscreenBtn
                        }
                        onClicked: {
                            searchEdit.text = ""
                            LauncherController.setCurrentFrameToWindowedFrame()
                        }
                    }

                    PageIndicator {
                        Accessible.id: "FullscreenFrame_PageIndicator"
                        id: indicator
                        objectName: "Indicator"

                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.verticalCenter: parent.verticalCenter
                        visible: count !== 1
                        count: searchResultGridViewContainer.visible ? 1 : listviewPage.count
                        currentIndex: searchResultGridViewContainer.visible ? 1 : listviewPage.currentIndex
                        interactive: true
                        spacing: 10
                        delegate: Rectangle {
                            width: 8
                            height: 8

                            radius: width / 2
                            color: Qt.rgba(255, 255, 255, index === indicator.currentIndex ? 0.9 : pressed ? 0.5 : 0.2)
                            OutsideBoxBorder {
                                anchors.fill: parent
                                radius: parent.radius
                                width: 1
                                color: Qt.rgba(0, 0, 0, 0.1)
                            }
                        }
                        onCurrentIndexChanged: {
                            if (listviewPage.currentIndex !== currentIndex) {
                                listviewPage.changedByNonKeyboard = true
                            }
                        }
                    }
                }
            }

            Item {
                id: pageArea
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                property int pageSourceRevision: 0

                function pageSourceAt(index) {
                    return pageSources.itemAt(index)
                }

                function currentPageSource() {
                    return pageSourceAt(listviewPage.currentIndex)
                }

                readonly property bool pagerAnimating: listviewPage.visible
                    && (listviewPage.moving || listviewPage.flicking || listviewPage.dragging
                        || Math.abs(listviewPage.contentX - listviewPage.currentIndex * listviewPage.width) > 1)

                property bool pageDragTracking: false
                property bool manualPageDragActive: false
                property int manualPageDragSourceIndex: 0
                property real pageDragStartX: 0
                property real pageDragStartY: 0
                property real pageDragStartContentX: 0

                onPagerAnimatingChanged: {
                    if (!pagerAnimating)
                        Qt.callLater(baseLayer.ensureCurrentPageFocus)
                }

                function beginPageDrag(x, y) {
                    if (!listviewPage.visible || !listviewPage.interactive || pagerAnimating
                            || listviewPage.count <= 1 || folderGridViewPopup.visible
                            || dndItem.currentlyDraggedId !== "") {
                        return
                    }
                    pageDragTracking = true
                    manualPageDragActive = false
                    if (pageSnapBackAnimation.running)
                        pageSnapBackAnimation.stop()
                    manualPageDragSourceIndex = listviewPage.currentIndex
                    pageDragStartX = x
                    pageDragStartY = y
                    pageDragStartContentX = listviewPage.contentX
                }

                function updatePageDrag(x, y) {
                    if (!pageDragTracking)
                        return
                    let dx = x - pageDragStartX
                    let dy = y - pageDragStartY
                    if (!manualPageDragActive) {
                        if (Math.abs(dx) < 12 || Math.abs(dx) <= Math.abs(dy))
                            return
                        manualPageDragActive = true
                        if (!searchEdit.focus)
                            baseLayer.focus = true
                    }
                    let maxContentX = Math.max(0, (listviewPage.count - 1) * listviewPage.width)
                    listviewPage.contentX = Math.max(0, Math.min(maxContentX, pageDragStartContentX - dx))
                }

                function endPageDrag() {
                    if (!pageDragTracking)
                        return
                    pageDragTracking = false
                    if (!manualPageDragActive)
                        return
                    manualPageDragActive = false
                    let source = manualPageDragSourceIndex
                    let offset = listviewPage.contentX - source * listviewPage.width
                    let target = source
                    if (Math.abs(offset) > listviewPage.width * 0.2) {
                        target += offset > 0 ? 1 : -1
                        target = Math.max(0, Math.min(listviewPage.count - 1, target))
                    }
                    if (target !== listviewPage.currentIndex) {
                        listviewPage.changedByNonKeyboard = true
                        listviewPage.setCurrentIndex(target)
                    } else {
                        pageSnapBackAnimation.from = listviewPage.contentX
                        pageSnapBackAnimation.to = target * listviewPage.width
                        pageSnapBackAnimation.restart()
                    }
                }

                function cancelPageDrag() {
                    if (!pageDragTracking)
                        return
                    pageDragTracking = false
                    if (manualPageDragActive) {
                        manualPageDragActive = false
                        pageSnapBackAnimation.from = listviewPage.contentX
                        pageSnapBackAnimation.to = listviewPage.currentIndex * listviewPage.width
                        pageSnapBackAnimation.restart()
                    }
                }

                NumberAnimation {
                    id: pageSnapBackAnimation
                    target: listviewPage
                    property: "contentX"
                    duration: 180
                    easing.type: Easing.OutQuad
                }

                ItemsPageModel {
                    id: itemPageModel
                    sourceModel: ItemArrangementProxyModel
                }

                // Keep the live page trees stationary. The page ListView only
                // slides ShaderEffectSource snapshots of these fixed pages, so
                // DciIcon/Button/Label items never get transform notifications
                // or run polish/layout while the user is dragging pages.
                Item {
                    id: pageSourceHost
                    anchors.fill: parent
                    z: 2

                    Repeater {
                        id: pageSources
                        model: itemPageModel
                        onItemAdded: function(index, item) {
                            pageArea.pageSourceRevision += 1
                        }
                        onItemRemoved: function(index, item) {
                            pageArea.pageSourceRevision += 1
                        }

                        delegate: FocusScope {
                            Accessible.id: "FullscreenFrame_FocusScope"
                            id: listItem
                            objectName: "launcherPage"
                            x: 0
                            y: 0
                            width: pageSourceHost.width
                            height: pageSourceHost.height

                            property int viewIndex: index
                            property alias gridViewIndex: gridViewContainer.currentIndex
                            property alias snapshotSource: pageVisual
                            property alias gridView: gridViewContainer
                            readonly property bool isCurrentPage: viewIndex === listviewPage.currentIndex

                            // Only expose the current page to input while the
                            // page pager is at rest, or the drag-start page
                            // while a manual drag is in progress. Snapshot
                            // rendering still works when the live source is
                            // not visible.
                            visible: listviewPage.visible
                                  && viewIndex === (pageArea.manualPageDragActive
                                          ? pageArea.manualPageDragSourceIndex
                                          : listviewPage.currentIndex)
                                  && (pageArea.manualPageDragActive || !pageArea.pagerAnimating)

                            SortProxyModel {
                                id: proxyModel
                                sourceModel: MultipageSortFilterProxyModel {
                                    filterOnlyMode: true
                                    sourceModel: ItemArrangementProxyModel
                                    pageId: viewIndex
                                    folderId: 0
                                }
                                sortRole: ItemArrangementProxyModel.IndexInPageRole
                                sortColumn: 0
                            }

                            Item {
                                id: pageVisual
                                anchors.fill: parent

                                MouseArea {
                                    anchors.fill: parent
                                    acceptedButtons: Qt.RightButton | Qt.LeftButton
                                    enabled: !folderGridViewPopup.visible
                                    onClicked: function(mouse) {
                                        // FIXME: prevent the bug:https://bugreports.qt.io/browse/QTBUG-125139;
                                        if (mouse.button === Qt.RightButton) {
                                            mouse.accepted = false;
                                        } else if (!DebugHelper.avoidHideWindow) {
                                            LauncherController.visible = false
                                        }
                                    }
                                }

                                GridViewContainer {
                                    Accessible.id: "FullscreenFrame_Pane"
                                    id: gridViewContainer
                                    objectName: "gridViewContainer"
                                    anchors.fill: parent
                                    rows: 4
                                    columns: 8
                                    paddingColumns: 0.5
                                    model: proxyModel
                                    padding: 10
                                    interactive: false
                                    focus: true

                                    function checkPageSwitchState() {
                                        if (listItem.viewIndex !== listviewPage.currentIndex)
                                            return
                                        if (listviewPage.previousIndex === -1) {
                                            listviewPage.previousIndex = listviewPage.currentIndex
                                            return
                                        }
                                        // 如果是通过非键盘方式(滚轮/indicator)翻页，始终将焦点设置到第一个应用
                                        if (listviewPage.changedByNonKeyboard) {
                                            gridViewContainer.setPreviousPageSwitch(false)
                                            listviewPage.changedByNonKeyboard = false
                                        } else if (listviewPage.currentIndex + 1 === listviewPage.previousIndex || (listviewPage.previousIndex === 0 && listviewPage.currentIndex === listviewPage.count - 1)) {
                                            gridViewContainer.setPreviousPageSwitch(true)
                                        } else {
                                            gridViewContainer.setPreviousPageSwitch(false)
                                        }
                                        // 延迟更新previousIndex，避免重复处理
                                        Qt.callLater(function() {
                                            listviewPage.previousIndex = listviewPage.currentIndex
                                        })
                                    }
                                    Keys.onLeftPressed: function(event) {
                                        event.accepted = true

                                        let count = proxyModel.count
                                        if (count === 0) {
                                            return
                                        }

                                        let current = gridViewContainer.currentIndex
                                        if (current > 0) {
                                            gridViewContainer.currentIndex = current - 1
                                            return
                                        }

                                        let pageCount = itemPageModel.rowCount()
                                        if (pageCount <= 1) {
                                            gridViewContainer.currentIndex = count - 1
                                            return
                                        }

                                        listviewPage.changedByNonKeyboard = false
                                        listviewPage.previousIndex = listItem.viewIndex

                                        if (listItem.viewIndex === 0) {
                                            // is the 1st page, go to last page
                                            listviewPage.setCurrentIndex(pageCount - 1)
                                        } else {
                                            // not the 1st page, simply use SwipeView default behavior
                                            listviewPage.setCurrentIndex(listItem.viewIndex - 1)
                                        }
                                    }
                                    Keys.onRightPressed: function(event) {
                                        event.accepted = true

                                        let count = proxyModel.count
                                        if (count === 0) {
                                            return
                                        }

                                        let current = gridViewContainer.currentIndex
                                        if (current < count - 1) {
                                            gridViewContainer.currentIndex = current + 1
                                            return
                                        }

                                        let pageCount = itemPageModel.rowCount()
                                        if (pageCount <= 1) {
                                            gridViewContainer.currentIndex = 0
                                            return
                                        }

                                        listviewPage.changedByNonKeyboard = false

                                        if (listItem.viewIndex === (pageCount - 1) && pageCount > 1) {
                                            // is the last page, go to first page
                                            // mark this as a "next page" switch so that checkPageSwitchState
                                            // will select the first item on the target page
                                            listviewPage.previousIndex = 0
                                            listviewPage.setCurrentIndex(0)
                                        } else {
                                            // switch to the next page in order and also treat it as "next page"
                                            let nextPageIndex = listItem.viewIndex + 1
                                            listviewPage.previousIndex = nextPageIndex
                                            listviewPage.setCurrentIndex(nextPageIndex)
                                        }
                                    }
                                    activeGridViewFocusOnTab: listItem.isCurrentPage
                                    itemMove: Transition {
                                        id: itemMoveTransition
                                        enabled: false
                                        NumberAnimation {
                                            properties: "x,y"
                                            duration: 200
                                            easing.type: Easing.OutQuad
                                        }
                                    }
                                    delegate: DropArea {
                                        Keys.forwardTo: [iconItemDelegate]

                                        property bool isDragHover: false

                                        visible: !folderGridViewPopup.visible || folderGridViewPopup.currentFolderId !== Number(model.desktopId.replace("internal/folders/", ""))
                                        width: gridViewContainer.cellWidth
                                        height: gridViewContainer.cellHeight
                                        onEntered: function (drag) {
                                            if (folderGridViewPopup.opened) {
                                                folderGridViewPopup.close()
                                            }
                                            let dragId = drag.getDataAsString("text/x-dde-launcher-dnd-desktopId")
                                            if (dragId !== model.desktopId) {
                                                isDragHover = true
                                            }
                                            dndDropEnterTimer.dragId = dragId
                                            dndDropEnterTimer.restart()
                                        }
                                        onExited: {
                                            isDragHover = false
                                            dndDropEnterTimer.stop()
                                            dndDropEnterTimer.dragId = ""
                                        }
                                        onDropped: function (drop) {
                                            isDragHover = false
                                            dndDropEnterTimer.stop()
                                            dndDropEnterTimer.dragId = ""
                                            let dragId = drop.getDataAsString("text/x-dde-launcher-dnd-desktopId")
                                            let op = 0
                                            let sideOpPadding = width / 4
                                            if (drop.x < sideOpPadding) {
                                                op = -1
                                            } else if (drop.x > (width - sideOpPadding)) {
                                                op = 1
                                            }
                                            if (op === 0) {
                                                dndItem.mergeAnimTargetIcon = dndItem.currentlyDraggedIconName
                                                dndItem.mergeAnimTargetIcon2 = !folderIcons ? iconItemDelegate.iconSource : ""
                                                let cursorScene = mapToItem(null, drop.x, drop.y)
                                                let hs = dndItem.Drag.hotSpot
                                                dndItem.mergeAnimStartX = cursorScene.x - hs.x + dndItem.mergeSize / 2
                                                dndItem.mergeAnimStartY = cursorScene.y - hs.y + dndItem.mergeSize / 2
                                                dndItem.mergeAnimPending = true
                                            }
                                            dropOnItem(dragId, model.desktopId, op)
                                            proxyModel.sort(0)
                                        }

                                        Timer {
                                            id: dndDropEnterTimer
                                            interval: 400
                                            property string dragId: ""
                                            onTriggered: function() {
                                                if (dragId === "") return
                                                let op = 0
                                                let sideOpPadding = width / 4
                                                if (drag.x < sideOpPadding) {
                                                    op = -1
                                                } else if (drag.x > (width - sideOpPadding)) {
                                                    op = 1
                                                }
                                                if (op === 0) {
                                                    dndDropEnterTimer.restart()
                                                    return
                                                }
                                                dropOnItem(dragId, model.desktopId, op)
                                                proxyModel.sort(0)
                                            }
                                        }

                                        IconItemDelegate {
                                            Accessible.id: "FullscreenFrame_Pane_2"
                                            id: iconItemDelegate
                                            anchors {
                                                fill: parent
                                                margins: 5
                                            }
                                            enabled: !folderGridViewPopup.visible
                                            dndEnabled: !folderGridViewPopup.opened
                                            isDragHover: parent.isDragHover
                                            Drag.mimeData: Helper.generateDragMimeData(model.desktopId)
                                            opacity: dndItem.currentlyDraggedId !== model.desktopId ? 1 : 0
                                            iconSource: (iconName && iconName !== "") ? iconName : "application-x-desktop"
                                            icons: folderIcons
                                            iconScaleFactor: baseLayer.iconScaleFactor
                                            transformOrigin: Item.Center
                                            onItemClicked: {
                                                launchApp(desktopId)
                                            }
                                            onFolderClicked: {
                                                let idStr = model.desktopId
                                                let idNum = Number(idStr.replace("internal/folders/", ""))
                                                let itemPos = mapToItem(baseLayer, x, y)
                                                folderGridViewPopup.currentFolderId = idNum
                                                folderGridViewPopup.startPointX = itemPos.x + width / 2
                                                folderGridViewPopup.startPointY = itemPos.y + height / 2
                                                folderGridViewPopup.open()
                                                folderGridViewPopup.folderName = model.display.startsWith("internal/category/") ? getCategoryName(model.display.substring(18)) : model.display
                                                console.log("open folder id:" + idNum)
                                            }
                                            onMenuTriggered: {
                                                showContextMenu(this, model)
                                                baseLayer.focus = true
                                            }
                                        }
                                    }
                                    Connections {
                                        target: listviewPage
                                        function onCurrentIndexChanged() {
                                            gridViewContainer.checkPageSwitchState()
                                        }
                                    }
                                    Connections {
                                        target: dropArea
                                        function onDropped() {
                                            gridViewContainer.checkPageSwitchState()
                                        }
                                    }
                                    Timer {
                                        id: delayedEnableItemMoveTimer
                                        interval: 100
                                        onTriggered: function() {
                                            itemMoveTransition.enabled = true
                                        }
                                    }
                                    Connections {
                                        target: LauncherController
                                        function onCurrentFrameChanged() {
                                            // Disable itemMoveTransition on launch for bug https://pms.uniontech.com/bug-view-270945.html
                                            if (LauncherController.currentFrame === "WindowedFrame") {
                                                itemMoveTransition.enabled = false
                                            } else {
                                                delayedEnableItemMoveTimer.restart()
                                            }
                                        }
                                    }
                                    Component.onCompleted: {
                                        if (LauncherController.currentFrame === "FullscreenFrame") {
                                            itemMoveTransition.enabled = true
                                        }
                                        gridViewContainer.checkPageSwitchState()
                                    }
                                    Component.onDestruction: {
                                    }
                                }
                            }

                            // Permanently hide the live page visuals; ListView
                            // ShaderEffectSource delegates draw the snapshots.
                            // hideSource keeps pointer/keyboard input working.
                            ShaderEffectSource {
                                anchors.fill: parent
                                sourceItem: pageVisual
                                hideSource: true
                                visible: false
                                live: false
                            }
                        }
                    }
                }

                ListView {
                    Accessible.id: "FullscreenFrame_ListView"
                    id: listviewPage
                    objectName: "ListviewPage"

                    anchors.fill: parent
                    z: 0
                    snapMode: ListView.SnapOneItem
                    orientation: ListView.Horizontal
                    highlightRangeMode: ListView.StrictlyEnforceRange
                    highlightFollowsCurrentItem: true
                    highlightMoveDuration: 200
                    highlightMoveVelocity: -1
                    cacheBuffer: width

                    activeFocusOnTab: true
                    focus: true
                    visible: searchEdit.text === ""
                    interactive: !folderGridViewPopup.visible && dndItem.currentlyDraggedId === ""

                    currentIndex: indicator.currentIndex

                    property bool isDragging: false

                    onFlickStarted: {
                        if (!isDragging) {
                            cancelFlick()
                            contentX = currentIndex * width
                        }
                    }
                    onDragStarted: {
                        isDragging = true
                    }
                    onMovementEnded: {
                        isDragging = false
                        Qt.callLater(baseLayer.ensureCurrentPageFocus)
                    }
                    onFlickEnded: {
                        Qt.callLater(baseLayer.ensureCurrentPageFocus)
                    }
                    onCurrentIndexChanged: {
                        Qt.callLater(baseLayer.ensureCurrentPageFocus)
                    }
                    onActiveFocusChanged: {
                        if (activeFocus && searchEdit.text === "" && !folderGridViewPopup.opened) {
                            let page = pageArea.currentPageSource()
                            if (page && page.visible && page.gridView)
                                page.gridView.forceActiveFocus()
                        }
                    }
                    
                    function setCurrentIndex(index) {
                        listviewPage.currentIndex = index
                        listviewPage.currentIndex = Qt.binding(function() { return indicator.currentIndex })
                    }

                    property int previousIndex: -1
                    property bool changedByNonKeyboard: false
                    model: itemPageModel

                    delegate: ShaderEffectSource {
                        id: pageSnapshot
                        width: listviewPage.width
                        height: listviewPage.height
                        sourceItem: {
                            pageArea.pageSourceRevision
                            let page = pageSources.itemAt(index)
                            return page ? page.snapshotSource : null
                        }
                        hideSource: true
                        live: true
                        smooth: true
                        opacity: folderGridViewPopup.visible ? 0.2 : 1
                        Behavior on opacity {
                            NumberAnimation { duration: 200; easing.type: Easing.OutQuad }
                        }
                    }

                    Component.onCompleted: {
                        listviewPage.setCurrentIndex(0)
                    }
                }

                // During page animations, prevent pointer events from falling
                // through to the ListView delegate snapshots underneath.
                MouseArea {
                    id: pageInteractionBlocker
                    anchors.fill: parent
                    z: 1
                    visible: pageArea.pagerAnimating && !pageArea.manualPageDragActive
                    enabled: visible
                    acceptedButtons: Qt.AllButtons
                    hoverEnabled: true
                    preventStealing: true
                }

                // Page dragging must work over the GridView/TapHandler area
                // as well as the empty margins. Child icon drags keep their own
                // grab, so dragging an app icon still starts drag-and-drop.
                DragHandler {
                    id: pageDragHandler
                    target: null
                    enabled: listviewPage.visible && listviewPage.interactive
                        && (!pageArea.pagerAnimating || pageArea.manualPageDragActive)
                    // QtWayland can report pointer devices as TouchPad; accept
                    // every pointer device rather than excluding them.
                    acceptedDevices: PointerDevice.AllDevices
                    acceptedButtons: Qt.LeftButton
                    onActiveChanged: {
                        if (active) {
                            pageArea.beginPageDrag(centroid.scenePressPosition.x,
                                                   centroid.scenePressPosition.y)
                            pageArea.updatePageDrag(centroid.scenePosition.x,
                                                    centroid.scenePosition.y)
                        } else {
                            pageArea.endPageDrag()
                        }
                    }
                    onCentroidChanged: {
                        if (active) {
                            pageArea.updatePageDrag(centroid.scenePosition.x,
                                                    centroid.scenePosition.y)
                        }
                    }
                    onCanceled: {
                        pageArea.cancelPageDrag()
                    }
                }

                // Catch wheel events that land on icon delegates/backgrounds in
                // the live source page (which is now a sibling of the ListView).
                WheelHandler {
                    id: pageWheelHandler
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: function(event) {
                        if (!listviewPage.visible || searchEdit.text !== "")
                            return
                        if (folderGridViewPopup.visible || dndItem.currentlyDraggedId !== "")
                            return
                        if (flipPageDelay.running || pageArea.manualPageDragActive || pageArea.pagerAnimating)
                            return
                        let xDelta = event.angleDelta.x / 8
                        let yDelta = event.angleDelta.y / 8
                        if (xDelta === 0 && yDelta === 0) {
                            xDelta = event.pixelDelta.x / 8
                            yDelta = event.pixelDelta.y / 8
                        }
                        let toPage = 0
                        if (yDelta !== 0)
                            toPage = yDelta > 0 ? -1 : 1
                        else if (xDelta !== 0)
                            toPage = xDelta > 0 ? 1 : -1
                        if (toPage === 0)
                            return
                        event.accepted = true
                        flipPageDelay.start()
                        if (!searchEdit.focus)
                            baseLayer.focus = true
                        listviewPage.changedByNonKeyboard = true
                        if (toPage < 0)
                            decrementPageIndex(listviewPage)
                        else
                            incrementPageIndex(listviewPage)
                    }
                }

                DelegateModel {
                    id: delegateSearchResultModel
                    model: SearchFilterProxyModel
                    delegate: IconItemDelegate {
                        Accessible.id: "FullscreenFrame_Pane_5"
                        iconSource: iconName
                        width: searchResultGridViewContainer.cellWidth
                        height: searchResultGridViewContainer.cellHeight
                        padding: 5
                        iconScaleFactor: baseLayer.iconScaleFactor
                        transformOrigin: Item.Center
                        onItemClicked: {
                            launchApp(desktopId)
                        }
                        onMenuTriggered: {
                            showContextMenu(this, model)
                        }
                    }
                }

                GridViewContainer {
                    Accessible.id: "FullscreenFrame_Pane_6"
                    id: searchResultGridViewContainer
                    objectName: "SearchResultGridViewContainer"
                    Accessible.role: Accessible.Pane

                    anchors.fill: parent
                    visible: searchEdit.text !== ""
                    activeFocusOnTab: visible && gridViewFocus
                    focus: true
                    alwaysShowHighlighted: true

                    rows: 4
                    columns: 8
                    paddingColumns: 0.5
                    placeholderIcon: "search_no_result"
                    placeholderText: qsTranslate("SearchResultView", "No search results")
                    placeholderIconSize: 256
                    model: delegateSearchResultModel
                    padding: 10
                    interactive: true
                    vScrollBar: ScrollBar {
                        Accessible.id: "FullscreenFrame_ScrollBar"
                        objectName: "GridViewContainer_ScrollBar"
                        visible: parent.model.count > 4 * 8
                        active: parent.model.count > 4 * 8
                    }
                }
            }


            SearchEdit {
                Accessible.id: "FullscreenFrame_SearchEdit"
                id: searchEdit
                objectName: "FullscreenSearchEdit"

                Layout.alignment: Qt.AlignHCenter
                implicitWidth: (parent.width / 2) > 280 ? 280 : (parent.width / 2)
                opacity: folderGridViewPopup.visible ? 0.4 : 1

                property Palette iconPalette: Palette {
                    normal {
                        crystal: Qt.rgba(1, 1, 1, 1)
                    }
                    normalDark {
                        crystal: Qt.rgba(1, 1, 1, 1)
                    }
                }
                placeholderTextColor: palette.brightText
                palette.windowText: ColorSelector.iconPalette

                KeyNavigation.up: searchEdit.text === "" ? listviewPage : searchResultGridViewContainer
                KeyNavigation.down: KeyNavigation.up
                Keys.onReturnPressed: {
                    if (searchEdit.text === "") {
                        baseLayer.focusCurrentPage()
                    } else {
                        searchResultGridViewContainer.currentItem?.itemClicked()
                    }
                }
                onTextChanged: {
                    searchEdit.focus = true
                    SearchFilterProxyModel.setFilterRegularExpression(text.trim())
                    // reset highlighted item
                    if (searchResultGridViewContainer.visible) {
                        if (delegateSearchResultModel.count > 0) {
                            searchResultGridViewContainer.currentIndex = 0
                        }
                    }
                }
            }
        }

        FolderGridViewPopup {
            id: folderGridViewPopup
            objectName: "FolderGridViewPopup"
            cs: searchResultGridViewContainer.cellHeight
            centerPosition: Qt.point(curPointX, curPointY)

            property int startPointX: 0
            property int startPointY: 0
            readonly property point endPoint: Qt.point((parent.width - parent.rightPadding + parent.leftPadding) / 2, (parent.height - parent.bottomPadding + parent.topPadding) / 2)
            property int curPointX: 0
            property int curPointY: 0

            enter: Transition {
                ParallelAnimation {
                    NumberAnimation {
                        duration: 200
                        properties: "scale"
                        easing.type: Easing.OutQuad
                        from: 0.2
                        to: 1
                    }
                    NumberAnimation {
                        duration: 200
                        properties: "curPointX"
                        easing.type: Easing.OutQuad
                        from: folderGridViewPopup.startPointX
                        to: folderGridViewPopup.endPoint.x
                    }
                    NumberAnimation {
                        duration: 200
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
                        duration: 200
                        properties: "scale"
                        easing.type: Easing.InQuad
                        from: 1
                        to: 0.2
                    }
                    NumberAnimation {
                        duration: 200
                        properties: "curPointX"
                        easing.type: Easing.InQuad
                        to: folderGridViewPopup.startPointX
                        from: folderGridViewPopup.endPoint.x
                    }
                    NumberAnimation {
                        duration: 200
                        properties: "curPointY"
                        easing.type: Easing.InQuad
                        to: folderGridViewPopup.startPointY
                        from: folderGridViewPopup.endPoint.y
                    }
                }
            }
        }

        Keys.forwardTo: [searchEdit]
        Keys.onPressed: function(event) {
            if (baseLayer.focus === true) {
                // the SearchEdit will catch the key event first, and events that it won't accept will then got here
                switch (event.key) {
                case Qt.Key_Up:
                case Qt.Key_Down:
                case Qt.Key_Left:
                case Qt.Key_Right:
                case Qt.Key_Enter:
                case Qt.Key_Return:
                    baseLayer.focusCurrentPage()
                }
            }
        }

        Keys.onEscapePressed: {
            if (!DebugHelper.avoidHideWindow) {
                LauncherController.visible = false;
            }
        }

        Connections {
            target: LauncherController
            function onVisibleChanged() {
                if (LauncherController.visible) {
                    if (LauncherController.currentFrame !== "FullscreenFrame")
                        return
                    baseLayer.forceActiveFocus()
                    Qt.callLater(() => {
                        if (baseLayer.Window.active && !baseLayer.activeFocus && !searchEdit.activeFocus) {
                            console.warn("[LaunchpadFocus] FullscreenFrame: BUG_WARNING - baseLayer failed to acquire activeFocus after forceActiveFocus()!")
                        }
                    })
                    return
                }
                // clear searchEdit text
                searchEdit.text = ""
                let currentPage = pageArea.currentPageSource()
                if (currentPage) {
                    currentPage.gridViewIndex = 0
                }
                // close folder popup
                if (folderGridViewPopup.visible) folderGridViewPopup.close()
                // reset(remove) keyboard focus
                baseLayer.focus = true
            }
            function onCurrentFrameChanged() {
                if (LauncherController.currentFrame === "FullscreenFrame") {
                    listviewPage.changedByNonKeyboard = true
                    listviewPage.setCurrentIndex(0)
                }
            }
        }
    }
    onInputReceived: function(text){
        if (searchEdit.text !== "" || searchEdit.focus !== true) {
            searchEdit.text = text
            searchEdit.focus = true
        }
    }
}


