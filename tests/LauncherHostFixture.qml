// SPDX-FileCopyrightText: 2026 UnionTech Software Technology Co., Ltd.
//
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import org.deepin.ds 1.0
import org.deepin.ds.dock 1.0
import "../shell-launcher-applet/package"

Item {
    LauncherService { id: service }

    component TestHost: LauncherHost {
        required property int output
        coordinator: service
        panelScreen: Qt.application.screens[output]
        dockSize: 70
        dockPosition: Dock.Bottom
        popupOffset: dockSize
        primary: output === 0
        iconOffset: 35 + output * 50
    }

    TestHost { id: a; output: 0 }
    TestHost { id: b; output: 1 }
    readonly property string last: service.lastScreen
    // The offscreen backend exposes LayerShell's inputs but has no compositor.
    readonly property int leftMargin: b.currentFrame.DLayerShellWindow.leftMargin
    readonly property int topMargin: b.currentFrame.DLayerShellWindow.topMargin
    readonly property int rightMargin: b.currentFrame.DLayerShellWindow.rightMargin
    readonly property int bottomMargin: b.currentFrame.DLayerShellWindow.bottomMargin
    readonly property bool anchoredRight: !!(b.currentFrame.DLayerShellWindow.anchors & DLayerShellWindow.AnchorRight)
    readonly property bool anchoredBottom: !!(b.currentFrame.DLayerShellWindow.anchors & DLayerShellWindow.AnchorBottom)
    readonly property int gap: b.currentFrame.gap
    function clickSecond() { b.toggle() }
    function moveFirst() { a.iconOffset += 30 }
    function moveSecond() { b.iconOffset += 25 }
    function centerSecond() { b.iconOffset += (b.panelScreen.width - 400) / 2 }
    function rightSecond() {
        b.popupOffset = 48
        b.iconOffset = 75
        b.dockPosition = Dock.Right
    }
    function leftSecond() { b.dockPosition = Dock.Left }
    function topSecond() {
        b.dockPosition = Dock.Top
        b.popupOffset = 0 // already reserved by the compositor
        b.iconOffset = b.panelScreen.width
    }
    function removeSecond() { b.detach() }
}
