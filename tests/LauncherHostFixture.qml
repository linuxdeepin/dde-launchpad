// SPDX-FileCopyrightText: 2026 UnionTech Software Technology Co., Ltd.
//
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import org.deepin.ds 1.0
import "../shell-launcher-applet/package"

Item {
    LauncherService { id: service }

    // Use real layer-shell attachments and different output origins. Neither
    // the button nor the service implements a positioning callback.
    component TestDock: Window {
        required property int output
        readonly property alias button: button
        readonly property alias strip: strip
        screen: Qt.application.screens[output]
        x: screen.virtualX
        y: screen.virtualY + screen.height - height
        width: screen.width
        height: 70
        DLayerShellWindow.anchors: DLayerShellWindow.AnchorBottom | DLayerShellWindow.AnchorLeft | DLayerShellWindow.AnchorRight

        Item {
            id: strip
            x: 35 + output * 50
            LauncherHost {
                id: button
                coordinator: service
                anchorItem: strip
                dockSize: 70
                primary: output === 0
                screenName: Qt.application.screens[output].name
            }
        }
    }

    TestDock { id: a; output: 0 }
    TestDock { id: b; output: 1 }
    property string last: service.lastScreen
    function clickSecond() { b.button.toggle() }
    function moveFirst() { a.strip.x += 30 }
    function moveSecond() { b.strip.x += 25 }
    function centerSecond() {
        b.width = 400
        b.DLayerShellWindow.anchors = DLayerShellWindow.AnchorBottom
    }
    function rightSecond() {
        b.width = 48
        b.height = b.screen.height
        b.strip.y = 75
        b.DLayerShellWindow.anchors = DLayerShellWindow.AnchorRight | DLayerShellWindow.AnchorTop | DLayerShellWindow.AnchorBottom
    }
    function removeSecond() { b.button.detach() }
}
