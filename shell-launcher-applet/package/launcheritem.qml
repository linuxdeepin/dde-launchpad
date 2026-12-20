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
    implicitWidth: useColumnLayout ? Panel.dockSize : Panel.itemMaxSize * 0.8
    implicitHeight: useColumnLayout ? Panel.itemMaxSize * 0.8 : Panel.dockSize

    readonly property bool primary: Panel.primary
    readonly property string screenName: Panel.screenName
    readonly property int dockSize: Panel.dockSize
    readonly property var positionPopup: Panel.requestPopupPosition.bind(Panel)
    property var trigger
    readonly property var coordinator: Applet.service.rootObject
    readonly property bool launcherActive: !!coordinator && coordinator.opened && coordinator.currentButton === launcher

    Binding {
        target: Panel
        property: "launcherShown"
        value: launcher.launcherActive
    }
    Component.onCompleted: trigger = coordinator.attach(launcher)
    Component.onDestruction: if (coordinator) coordinator.detach(launcher)
    Connections {
        target: Applet
        function onAboutToRemove() { if (launcher.coordinator) launcher.coordinator.detach(launcher) }
    }

    function anchorPoint() {
        return icon.mapToItem(null, 0, 0)
    }

    function toggleLauncher() {
        if (trigger)
            trigger(anchorPoint())
        toolTip.close()
    }

    Connections {
        target: Panel
        function onLayoutChanged() { launcher.updateAnchor() }
        function onGeometryChanged() { launcher.updateAnchor() }
        function onPositionChanged() { launcher.updateAnchor() }
        function onScreenNameChanged() { launcher.updateAnchor() }
        function onViewDeactivated() {
            if (launcher.launcherActive)
                LauncherController.hideWithTimer()
        }
        function onLeftEdgeClicked(minOrder) {
            if (launcher.dockOrder === minOrder)
                launcher.toggleLauncher()
        }
    }

    function updateAnchor() {
        if (launcherActive)
            Qt.callLater(coordinator.reposition)
    }

    PanelToolTip {
        id: toolTip
        text: qsTr("launchpad")
        toolTipX: DockPanelPositioner.x
        toolTipY: DockPanelPositioner.y
    }

    D.DciIcon {
        id: icon
        onXChanged: launcher.updateAnchor()
        onYChanged: launcher.updateAnchor()
        anchors.centerIn: parent
        name: Applet.iconName
        scale: Panel.iconSize / Dock.MAX_DOCK_TASKMANAGER_ICON_SIZE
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

