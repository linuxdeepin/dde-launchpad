// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
//
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import org.deepin.launchpad 1.0

Item {
    id: coordinator
    property var buttons: []
    property var sourceButton: null
    property var lastScreen: null

    function attach(button) {
        if (!buttons.includes(button))
            buttons = buttons.concat([button])
    }

    function detach(button) {
        buttons = buttons.filter(other => other && other !== button)
        if (sourceButton === button) {
            LauncherController.visible = false
            sourceButton = null
        }
    }

    function preferredButton() {
        const live = buttons.filter(button => button && button.output && button.dockWindow)
        return live.find(button => button.output === lastScreen)
                || live.find(button => button.primary) || live[0]
    }

    function select(button) {
        if (!button || !buttons.includes(button) || !button.output || !button.dockWindow)
            return false
        LauncherController.cancelHide()
        LauncherController.currentScreen = button.output.name
        sourceButton = button
        host.active = true
        return host.status === Loader.Ready
    }

    function toggle(button) {
        if (LauncherController.visible && sourceButton === button) {
            LauncherController.visible = false
        } else if (select(button)) {
            LauncherController.visible = true
        }
    }

    Connections {
        target: LauncherController
        function onVisibleChanged() {
            if (!LauncherController.visible)
                coordinator.sourceButton = null
            else if (!coordinator.sourceButton && !coordinator.select(coordinator.preferredButton()))
                LauncherController.visible = false
        }
    }

    // Keep one window set across all panel changes, including a period with no panels.
    Loader {
        id: host
        active: false
        sourceComponent: LauncherHost {
            sourceButton: coordinator.sourceButton
            onShown: frame => {
                if (sourceButton && sourceButton.output && frame.visible && frame.screen
                        && frame.screen.name === sourceButton.output.name)
                    coordinator.lastScreen = sourceButton.output
            }
        }
    }
    Component.onDestruction: LauncherController.visible = false
}
