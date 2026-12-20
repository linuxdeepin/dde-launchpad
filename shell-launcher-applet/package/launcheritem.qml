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
    implicitWidth: useColumnLayout ? Panel.rootObject.dockSize : Panel.rootObject.dockItemMaxSize * 0.8
    implicitHeight: useColumnLayout ? Panel.rootObject.dockItemMaxSize * 0.8 : Panel.rootObject.dockSize

    readonly property var dockWindow: Panel.rootObject
    readonly property var coordinator: Applet.service.rootObject
    readonly property var output: Panel.dockScreen
    readonly property bool primary: Panel.primary
    readonly property bool launcherActive: !!coordinator && coordinator.sourceButton === launcher && LauncherController.visible

    Binding {
        target: Panel
        property: "launcherShown"
        value: launcher.launcherActive
    }
    Connections {
        target: Applet
        function onAboutToRemove() { if (launcher.coordinator) launcher.coordinator.detach(launcher) }
    }
    Component.onDestruction: if (coordinator) coordinator.detach(launcher)

    function toggleLauncher() {
        updateItemPos()
        coordinator.toggle(launcher)
        toolTip.close()
    }

    Connections {
        target: Panel.rootObject
        function onDockCenterPartPosChanged()
        {
            updateItemPos()
        }
        function onWidthChanged() {
            Qt.callLater(updateItemPos)
        }
        function onHeightChanged() {
            Qt.callLater(updateItemPos)
        }
        function onViewDeactivated() {
            if (launcher.launcherActive) {
                LauncherController.hideWithTimer()
            }
        }
    }

    Connections {
        target: Panel
        function onLeftEdgeClicked(minOrder) {
            if (launcher.dockOrder == minOrder) {
                toggleLauncher()
            }
        }
    }

    property point itemPos: Qt.point(0, 0)
    function updateItemPos()
    {
        var lX = icon.mapToItem(null, 0, 0).x
        var lY = icon.mapToItem(null, 0, 0).y
        launcher.itemPos = Qt.point(lX, lY)
    }
    Component.onCompleted: {
        updateItemPos()
        coordinator.attach(launcher)
    }

    PanelToolTip {
        id: toolTip
        text: qsTr("launchpad")
        toolTipX: DockPanelPositioner.x
        toolTipY: DockPanelPositioner.y
    }

    D.DciIcon {
        id: icon
        anchors.centerIn: parent
        name: Applet.iconName
        scale: Panel.rootObject.dockItemMaxSize * 9 / 14 / Dock.MAX_DOCK_TASKMANAGER_ICON_SIZE
        // 9:14 (iconSize/dockHeight)
        sourceSize: Qt.size(Dock.MAX_DOCK_TASKMANAGER_ICON_SIZE, Dock.MAX_DOCK_TASKMANAGER_ICON_SIZE)
        onXChanged: updateItemPos()
        onYChanged: updateItemPos()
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

