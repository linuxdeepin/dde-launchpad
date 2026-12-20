// SPDX-FileCopyrightText: 2026 UnionTech Software Technology Co., Ltd.
//
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import "../shell-launcher-applet/package"

Item {
    LauncherService { id: service }
    // No Panel or native dock window is exposed to the service.
    component TestButton: Item {
        required property int output
        property int dockSize: 70
        property bool primary: output === 0
        property string screenName: Qt.application.screens[output].name
        property var trigger
        function anchorPoint() { return Qt.point(35 + output * 50, 10) }
        function positionPopup(frame, point, fullscreen, spacing) {
            if (point.x !== anchorPoint().x)
                return
            const screen = Qt.application.screens[output]
            frame.screen = screen
            frame.x = screen.virtualX + point.x
            frame.y = screen.virtualY + screen.height - dockSize - frame.height - spacing
        }
    }
    TestButton { id: a; output: 0 }
    TestButton { id: b; output: 1 }
    Component.onCompleted: {
        a.trigger = service.attach(a)
        b.trigger = service.attach(b)
    }
    property string last: service.lastScreen
    function clickSecond() { b.trigger(b.anchorPoint()) }
    function removeSecond() { service.detach(b) }
}
