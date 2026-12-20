// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
//
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import org.deepin.launchpad 1.0

Item {
    id: service
    property var buttons: []
    property QtObject currentButton: null
    property string lastScreen: ""
    readonly property bool opened: LauncherController.visible
    readonly property Window frame: host.item?.currentFrame ?? null

    // Bind the source once. Clicks carry only the panel-local coordinates.
    function attach(button) {
        buttons = buttons.concat([button])
        return point => {
            if (!buttons.includes(button))
                return
            if (opened && button === currentButton)
                LauncherController.visible = false
            else
                show(button, point)
        }
    }

    function detach(button) {
        buttons = buttons.filter(item => item && item !== button)
        if (currentButton === button) {
            currentButton = null
            LauncherController.visible = false
        }
    }

    function show(button, point) {
        LauncherController.cancelHide()
        currentButton = button
        host.active = true
        if (host.status !== Loader.Ready) {
            currentButton = null
            LauncherController.visible = false
            return
        }
        place(point)
        LauncherController.visible = true
        Qt.callLater(activate)
    }

    onOpenedChanged: {
        if (!opened) {
            currentButton = null
        } else if (!currentButton) {
            // Only a shortcut or D-Bus request has no originating button.
            const button = (lastScreen && buttons.find(item => item?.screenName === lastScreen))
                        || buttons.find(item => item?.primary) || buttons.find(item => !!item)
            if (button)
                show(button, button.anchorPoint())
            else
                LauncherController.visible = false
        }
    }

    function place(point) {
        if (currentButton && frame)
            currentButton.positionPopup(frame, point, host.item.fullscreen, DesktopIntegration.dockSpacing)
    }

    function reposition() {
        if (currentButton)
            place(currentButton.anchorPoint())
    }

    function activate() {
        if (!opened || !currentButton || !frame?.visible)
            return
        // X11 may center a window when it is first mapped. Reapply the anchor once visible.
        reposition()
        frame.requestActivate()
        rememberScreen()
    }

    function rememberScreen() {
        if (opened && frame?.visible && currentButton?.screenName && frame.screen?.name === currentButton.screenName) {
            lastScreen = currentButton.screenName
            LauncherController.currentScreen = lastScreen
        }
    }

    onFrameChanged: if (frame) reposition()
    Connections {
        target: service.frame
        function onVisibleChanged() { if (service.frame?.visible) Qt.callLater(service.activate) }
        function onScreenChanged() { Qt.callLater(service.rememberScreen) }
    }
    Loader {
        id: host
        active: false
        sourceComponent: LauncherHost { currentButton: service.currentButton }
    }
    Component.onDestruction: LauncherController.visible = false
}
