// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
//
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import org.deepin.launchpad 1.0

Item {
    property var hosts: []
    property QtObject currentHost: null
    property string lastScreen: ""
    readonly property bool opened: LauncherController.visible

    function attach(host) {
        hosts = hosts.concat([host])
    }

    function detach(host) {
        hosts = hosts.filter(item => item && item !== host)
        if (currentHost === host) {
            currentHost = null
            LauncherController.visible = false
        }
    }

    // The public launcher has one active entry. Each entry owns its windows.
    function show(host) {
        if (!hosts.includes(host))
            return
        LauncherController.cancelHide()
        currentHost = host
        LauncherController.visible = true
    }

    onOpenedChanged: {
        if (!opened) {
            currentHost = null
        } else if (!currentHost) {
            // Keyboard and D-Bus activation have no originating button.
            const host = (lastScreen && hosts.find(item => item?.screenName === lastScreen))
                      || hosts.find(item => item?.primary) || hosts.find(item => !!item)
            if (host)
                show(host)
            else
                LauncherController.visible = false
        }
    }

    Component.onDestruction: LauncherController.visible = false
}
