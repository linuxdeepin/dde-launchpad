// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
//
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15

import org.deepin.dtk 1.0
import org.deepin.dtk.style 1.0 as DStyle

import org.deepin.ds 1.0
import org.deepin.dtk 1.0 as D
import org.deepin.ds.dock 1.0

import org.deepin.launchpad 1.0
import org.deepin.launchpad.models 1.0
import org.deepin.launchpad.windowed 1.0

AppletItem {
    id: launcher
    property bool useColumnLayout: Panel.position % 2
    property int dockOrder: 12
    // 1:4 the distance between app : dock height; get width/height≈0.8
    implicitWidth: useColumnLayout ? Panel.dockSize : Panel.rootObject.dockItemMaxSize * 0.8
    implicitHeight: useColumnLayout ? Panel.rootObject.dockItemMaxSize * 0.8 : Panel.dockSize

    property bool removed: false
    readonly property bool fullscreen: LauncherController.currentFrame !== "WindowedFrame"
    readonly property bool opened: !removed && LauncherController.visible && Applet.service.activePanelId === Panel.id

    // Keyboard and D-Bus activation reuse the last panel, defaulting to the main dock.
    Connections {
        target: LauncherController
        function onVisibleChanged() {
            if (LauncherController.visible && !launcher.removed && !Applet.service.activePanelId && Panel.compatibility)
                Applet.service.activePanelId = Panel.id
        }
    }

    function toggleLauncher() {
        if (removed)
            return
        if (opened) {
            LauncherController.visible = false
        } else {
            LauncherController.cancelHide()
            Applet.service.activePanelId = Panel.id
            LauncherController.visible = true
        }
        toolTip.close()
    }

    Connections {
        target: Applet
        function onAboutToRemove() {
            if (Applet.service.activePanelId === Panel.id) {
                LauncherController.visible = false
                Applet.service.activePanelId = ""
            }
            launcher.removed = true
        }
    }

    Binding {
        target: Panel
        property: "launcherShown"
        value: launcher.opened
    }

    property point iconPoint
    function updateIconPoint() {
        iconPoint = icon.mapToItem(null, 0, 0)
    }
    onXChanged: if (opened) updateIconPoint()
    onYChanged: if (opened) updateIconPoint()
    onOpenedChanged: if (opened) updateIconPoint()

    function activate() {
        const frame = fullscreen ? fullscreenFrame : windowedModeLauncher
        if (opened && frame.visible) {
            LauncherController.currentScreen = frame.screen.name
            frame.requestActivate()
        }
    }

    Connections {
        target: Panel.rootObject
        function onDockCenterPartPosChanged() {
            if (launcher.opened)
                launcher.updateIconPoint()
        }
        function onViewDeactivated() {
            if (launcher.opened)
                LauncherController.hideWithTimer()
        }
    }

    Connections {
        target: Panel
        function onRequestClosePopup() {
            if (windowedModeLauncher.visible)
                LauncherController.hideWithTimer()
        }
        function onLeftEdgeClicked(minOrder) {
            if (launcher.dockOrder === minOrder)
                launcher.toggleLauncher()
        }
    }

    function decrementPageIndex(pages) {
        if (pages.currentIndex === 0 && pages.count > 1) {
            // pages.setCurrentIndex(pages.count - 1)
        } else {
            pages.decrementCurrentIndex()
        }

        closeContextMenu()
    }

    function incrementPageIndex(pages) {
        if (pages.currentIndex === pages.count - 1 && pages.count > 1) {
            // pages.setCurrentIndex(0)
        } else {
            pages.incrementCurrentIndex()
        }

        closeContextMenu()
    }

    property var activeMenu: null
    property Component appContextMenuCom: AppItemMenu { }
    function showContextMenu(obj, model, additionalProps = {}) {
        if (!obj || !obj.Window.window) {
            console.log("obj or obj.Window.window is null")
            return
        }
        closeContextMenu()

        const menu = appContextMenuCom.createObject(obj.Window.window.contentItem, Object.assign({
            display: model.display,
            desktopId: model.desktopId,
            iconName: model.iconName,
            hideDisplayScalingMenu: Math.abs(DesktopIntegration.scaleFactor - 1.0) < 0.0001,
            hideMoveToTopMenu: true,
            autoStart: model.autoStart
        }, additionalProps));
        menu.closed.connect(menu.destroy)
        menu.popup();

        activeMenu = menu
    }

    function closeContextMenu() {
        if (activeMenu) {
            activeMenu.close()
            activeMenu = null
        }
    }

    function getCategoryName(section) {
        switch (Number(section)) {
        case AppsModel.ddeCategories.Internet:
            return qsTr("Internet");
        case AppsModel.ddeCategories.Chat:
            return qsTr("Chat");
        case AppsModel.ddeCategories.Music:
            return qsTr("Music");
        case AppsModel.ddeCategories.Video:
            return qsTr("Video");
        case AppsModel.ddeCategories.Graphics:
            return qsTr("Graphics");
        case AppsModel.ddeCategories.Game:
            return qsTr("Games");
        case AppsModel.ddeCategories.Office:
            return qsTr("Office");
        case AppsModel.ddeCategories.Reading:
            return qsTr("Reading");
        case AppsModel.ddeCategories.Development:
            return qsTr("Development");
        case AppsModel.ddeCategories.System:
            return qsTr("System");
        default:
            return qsTr("Others");
        }
    }

    function launchApp(desktopId) {
        DesktopIntegration.launchByDesktopId(desktopId);
        LauncherController.visible = false;
    }

    PanelToolTip {
        id: toolTip
        text: qsTr("launchpad")
        toolTipX: DockPanelPositioner.x
        toolTipY: DockPanelPositioner.y
    }

    property var fullscreenFrame: ApplicationWindow {
        objectName: "FullscreenFrameApplicationWindow"
        title: "org.deepin.ds.launchpad.fullscreen"
        visible: launcher.opened && launcher.fullscreen
        // Set transparent on kwin will cause abnormal rounded corners in FolderPopup, Bug: 10219
        color: DesktopIntegration.isTreeLand() ? "transparent" : palette.window
        transientParent: null

        DLayerShellWindow.anchors: DLayerShellWindow.AnchorBottom | DLayerShellWindow.AnchorTop | DLayerShellWindow.AnchorLeft | DLayerShellWindow.AnchorRight
        DLayerShellWindow.layer: DLayerShellWindow.LayerTop
        DLayerShellWindow.keyboardInteractivity: DLayerShellWindow.KeyboardInteractivityOnDemand
        DLayerShellWindow.exclusionZone: -1
        DLayerShellWindow.scope: "dde-shell/launchpad"
        screen: Panel.rootObject.screen

        flags: {
            if (DebugHelper.useRegularWindow) return Qt.Window
            return Qt.FramelessWindowHint
        }

        DWindow.enabled: !DebugHelper.useRegularWindow
        DWindow.windowRadius: 0
        DWindow.enableSystemResize: false
        DWindow.enableSystemMove: false
        // Fullscreen mode: always assume dark theme
        DWindow.themeType: ApplicationHelper.DarkType
        DWindow.windowStartUpEffect: PlatformHandle.EffectOut

        onScreenChanged: if (visible) Qt.callLater(launcher.activate)
        onVisibleChanged: {
            if (visible) {
                Qt.callLater(launcher.activate)
                LauncherController.closeAllPopups()
            }
        }

        onActiveChanged: {
            if (!visible || !launcher.opened) return
            if (LauncherController.currentFrame !== "FullscreenFrame") {
                return
            }
            if (active) {
                LauncherController.cancelHide()
                return;
            }
            if (!active && !DebugHelper.avoidHideWindow) {
                LauncherController.hideWithTimer()
            }
        }

        Loader {
            anchors.fill: parent
            focus: true
            sourceComponent: FullscreenFrame {
                panelThickness: Panel.dockSize
                Accessible.id: "launcheritem_Pane"
                objectName: "Loader_FullscreenFrame"
            }

            Label {
                Accessible.id: "launcheritem_Label"
                visible: DebugHelper.qtDebugEnabled
                z: 999

                anchors.right: parent.right
                anchors.bottom: parent.bottom
                text: "/ / Under Construction / /"

                background: Rectangle {
                    color: Qt.rgba(1, 1, 0, 0.5)
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: { debugDialog.open() }
                }
            }
        }
    }

    Window {
        id: windowedModeLauncher

        objectName: "WindowedFrameApplicationWindow"
        title: "dde-shell/launchpad"
        visible: launcher.opened && !launcher.fullscreen
        width: 610
        height: 480
        transientParent: null
        color: "transparent"

        readonly property bool isDarkTheme: D.DTK.themeType === D.ApplicationHelper.DarkType
        DLayerShellWindow.keyboardInteractivity: DLayerShellWindow.KeyboardInteractivityOnDemand
        DLayerShellWindow.scope: "dde-shell/quick-launchpad"
        screen: Panel.rootObject.screen

        // LayerShell handles output origins, scale and the reserved zone.
        readonly property int edge: Panel.position
        readonly property bool vertical: edge === Dock.Left || edge === Dock.Right
        readonly property int gap: DesktopIntegration.dockSpacing
        readonly property int clearance: Panel.rootObject.popupOffset + gap
        readonly property int along: {
            const extent = vertical ? screen.height - height : screen.width - width
            const offset = vertical ? (screen.height - Panel.rootObject.height) / 2 + launcher.iconPoint.y
                                    : (screen.width - Panel.rootObject.width) / 2 + launcher.iconPoint.x
            return Math.max(gap, Math.min(offset, extent - gap))
        }
        DLayerShellWindow.anchors: (edge === Dock.Right ? DLayerShellWindow.AnchorRight : DLayerShellWindow.AnchorLeft)
                                | (edge === Dock.Bottom ? DLayerShellWindow.AnchorBottom : DLayerShellWindow.AnchorTop)
        DLayerShellWindow.leftMargin: vertical ? (edge === Dock.Left ? clearance : 0) : along
        DLayerShellWindow.topMargin: vertical ? along : (edge === Dock.Top ? clearance : 0)
        DLayerShellWindow.rightMargin: edge === Dock.Right ? clearance : 0
        DLayerShellWindow.bottomMargin: edge === Dock.Bottom ? clearance : 0

        flags: Qt.Window | Qt.FramelessWindowHint
        DWindow.themeType: D.DTK.themeType
        DWindow.enabled: true
        DWindow.windowRadius: D.DTK.platformTheme.windowRadius < 0 ? 12 : D.DTK.platformTheme.windowRadius
        DWindow.enableSystemResize: false
        DWindow.enableSystemMove: false
        DWindow.enableBlurWindow: true
        DWindow.shadowRadius: 40
        DWindow.shadowOffset: DesktopIntegration.isTreeLand() ? Qt.point(0, 10) : Qt.point(0, 25)
        DWindow.shadowColor: isDarkTheme ? Qt.rgba(0.23, 0.17, 0.17, 0.5) : Qt.rgba(0, 0, 0, 0.2)
        D.ColorSelector.family: D.Palette.CrystalColor

        StyledBehindWindowBlur {
            control: parent
            anchors.fill: parent
            blendColor: {
                const appearance = DS.applet("org.deepin.ds.dde-appearance")
                const appearanceOpacity = appearance ? appearance.opacity : -1
                if (valid) {
                    return DStyle.Style.control.selectColor(undefined,
                        Qt.rgba(235 / 255.0, 235 / 255.0, 235 / 255.0, appearanceOpacity >= 0 ? appearanceOpacity : 0.6),
                        Qt.rgba(0, 0, 0, appearanceOpacity >= 0 ? appearanceOpacity : 85 / 255))
                }
                return DStyle.Style.control.selectColor(undefined,
                    DStyle.Style.behindWindowBlur.lightNoBlurColor,
                    DStyle.Style.behindWindowBlur.darkNoBlurColor)
            }
        }

        D.InsideBoxBorder {
            anchors.fill: parent
            radius: WindowManagerHelper.hasComposite ? windowedModeLauncher.DWindow.windowRadius : 0
            color: windowedModeLauncher.isDarkTheme ? Qt.rgba(1, 1, 1, 0.15) : Qt.rgba(1, 1, 1, 0.55)
        }

        WindowedFrame {
            Accessible.id: "launcheritem_Pane_3"
            objectName: "Launcheritem_WindowedFrame"
            Accessible.role: Accessible.Pane
            anchors.fill: parent
        }

        onScreenChanged: if (visible) Qt.callLater(launcher.activate)
        onVisibleChanged: {
            if (visible) {
                Qt.callLater(launcher.activate)
                LauncherController.closeAllPopups()
            }
        }

        onActiveChanged: {
            if (!visible || !launcher.opened) return
            if (LauncherController.currentFrame !== "WindowedFrame")
                return
            if (active) {
                LauncherController.cancelHide()
            } else if (!DebugHelper.avoidHideWindow) {
                LauncherController.hideWithTimer()
            }
        }

        onClosing: {
            if (launcher.opened && !launcher.fullscreen)
                LauncherController.visible = false
        }
    }

    DialogWindow {
        id: confirmUninstallDlg

        property string appId: ""
        property string appName: ""

        DWindow.windowRadius: D.DTK.platformTheme.windowRadius
        Component.onCompleted: {
            DLayerShellWindow.anchors = DLayerShellWindow.AnchorNone
        }

        minimumWidth: layout.implicitWidth + 2 * DStyle.Style.dialogWindow.contentHMargin
        minimumHeight: layout.implicitHeight + DStyle.Style.dialogWindow.titleBarHeight
        maximumWidth: minimumWidth
        maximumHeight: minimumHeight

        onVisibleChanged: {
            if (!visible) {
                LauncherController.setAvoidHide(true)
                if (launcher.opened && launcher.fullscreen) {
                    fullscreenFrame.requestActivate()
                }
            }
        }

        ColumnLayout {
            id: layout
            spacing: 0
            Label {
                font: DTK.fontManager.t5
                text: qsTr("Are you sure you want to uninstall \"%1\"?").arg(confirmUninstallDlg.appName)
                wrapMode: Text.Wrap
                horizontalAlignment: Text.AlignHCenter
                Layout.preferredWidth: 400
                Layout.alignment: Qt.AlignCenter
                Layout.margins: 10
            }
            RowLayout {
                spacing: 10
                Layout.fillWidth: true
                Layout.topMargin: 20
                Layout.bottomMargin: 10

                Button {
                    id: cancelButton
                    Accessible.id: "launcheritem_Button"
                    objectName: "CancelButton_2"
                    Layout.fillWidth: true
                    text: qsTr("Cancel")
                    onClicked: {
                        confirmUninstallDlg.close()
                    }
                }
                WarningButton {
                    id: confirmButton
                    objectName: "ConfirmButton_2"
                    Accessible.id: "launcheritem_WarningButton"
                    Layout.fillWidth: true
                    text: qsTr("Confirm")
                    onClicked: {
                        DesktopIntegration.uninstallApp(confirmUninstallDlg.appId)
                        confirmUninstallDlg.close()
                    }
                }
            }
        }
    }

    D.DciIcon {
        id: icon
        onXChanged: if (launcher.opened) launcher.updateIconPoint()
        onYChanged: if (launcher.opened) launcher.updateIconPoint()
        anchors.centerIn: parent
        name: Applet.iconName
        scale: Panel.rootObject.dockItemIconSize / Dock.MAX_DOCK_TASKMANAGER_ICON_SIZE
        sourceSize: Qt.size(Dock.MAX_DOCK_TASKMANAGER_ICON_SIZE, Dock.MAX_DOCK_TASKMANAGER_ICON_SIZE)
    }

    TapHandler {
        id: tapHandler
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        gesturePolicy: TapHandler.WithinBounds
        onTapped: function (eventPoint, buttons) {
            if (buttons === Qt.LeftButton) {
                toggleLauncher()
            }
        }
    }

    TapHandler {
        acceptedButtons: Qt.NoButton
        acceptedDevices: PointerDevice.TouchScreen
        gesturePolicy: TapHandler.WithinBounds
        onTapped: function (eventPoint, buttons) {
            toggleLauncher()
        }
    }
    HoverHandler {
        onHoveredChanged: {
            if (hovered) {
                const point = launcher.mapToItem(null, launcher.width / 2, launcher.height / 2)
                toolTip.DockPanelPositioner.bounding = Qt.rect(point.x, point.y, toolTip.width, toolTip.height)
                toolTip.open()
            } else {
                toolTip.close()
            }
        }
    }
}

