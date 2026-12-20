// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
//
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import org.deepin.ds.dock 1.0
import org.deepin.launchpad 1.0

DockPanelAction {
    id: coordinator
    opened: LauncherController.visible
    fullscreen: LauncherController.currentFrame !== "WindowedFrame"
    target: host.item?.currentFrame ?? null
    spacing: DesktopIntegration.dockSpacing

    onShowRequested: {
        LauncherController.cancelHide()
        host.active = true
        LauncherController.visible = host.status === Loader.Ready
    }
    onHideRequested: LauncherController.visible = false
    // Appearance uses this hint to choose the wallpaper.
    onOutputNameChanged: if (outputName) LauncherController.currentScreen = outputName

    Loader {
        id: host
        active: false
        sourceComponent: LauncherHost { action: coordinator }
    }
    Component.onDestruction: LauncherController.visible = false
}
