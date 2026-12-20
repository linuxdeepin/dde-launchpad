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

    LauncherHost {
        id: host
        coordinator: Applet.service.rootObject
        anchorItem: icon
        primary: Panel.primary
        screenName: Panel.screenName
        dockSize: Panel.dockSize
    }

    Binding {
        target: Panel
        property: "launcherShown"
        value: host.opened
    }
    Connections {
        target: Applet
        function onAboutToRemove() { host.detach() }
    }

    function toggleLauncher() {
        host.toggle()
        toolTip.close()
    }

    Connections {
        target: Panel
        function onViewDeactivated() {
            if (host.opened)
                LauncherController.hideWithTimer()
        }
        function onLeftEdgeClicked(minOrder) {
            if (launcher.dockOrder === minOrder)
                launcher.toggleLauncher()
        }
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

