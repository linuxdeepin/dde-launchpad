# SPDX-FileCopyrightText: 2026 UnionTech Software Technology Co., Ltd.
# SPDX-License-Identifier: GPL-3.0-or-later

"""Exercise the built applet with two real Dock panels in an isolated D-Bus session."""

import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

build = Path(sys.argv[1])
source = Path(__file__).resolve().parents[1] / "shell-launcher-applet/package"
with tempfile.TemporaryDirectory() as home:
    root = Path(home)
    screens = root / "screens.json"
    screens.write_text('''{"screens":[{"name":"A","x":0,"y":0,"width":1920,"height":1080},
                                      {"name":"B","x":1920,"y":0,"width":1280,"height":720}]}''')
    package = root / "packages/org.deepin.ds.dock.launcherapplet"
    package.mkdir(parents=True)
    shutil.copy(source / "metadata.json", package)
    shutil.copy(source / "launcheritem.qml", package / "LauncherItem.qml")
    (package / "Panels.js").write_text(".pragma library\nvar buttons = {}\n")
    (package / "launcheritem.qml").write_text('''
import QtQuick
import "Panels.js" as Panels
import org.deepin.ds 1.0
import org.deepin.launchpad 1.0

LauncherItem {
    id: button
    readonly property var frame: data.find(w => w.objectName === "WindowedFrameApplicationWindow")
    function removeEntry() { Applet.aboutToRemove() }
    Component.onCompleted: if (Panel.multiple) Panels.buttons[Panel.rootObject.screen.name] = button

    Timer {
        interval: 300
        repeat: true
        running: Panel.multiple && Panel.rootObject.screen?.name === "B"
        property int step: 0
        onTriggered: {
            const a = Panels.buttons.A
            const b = Panels.buttons.B
            const state = [a.frame, b.frame, a.fullscreenFrame, b.fullscreenFrame]
                .filter(view => view.visible).map(view => view.objectName + view.screen.name)
            console.info("LAUNCHER", step, state.join(",") || "hidden")
            switch (++step) {
            case 1: LauncherController.currentFrame = "WindowedFrame"; LauncherController.visible = true; break
            case 2: b.toggleLauncher(); break
            case 3: b.toggleLauncher(); break
            case 4: LauncherController.visible = true; break
            case 5: LauncherController.currentFrame = "FullscreenFrame"; break
            case 6: b.removeEntry(); b.toggleLauncher(); break
            case 7: LauncherController.visible = true; break
            case 8: a.removeEntry(); LauncherController.visible = true; break
            case 9: console.info("LAUNCHER visible", LauncherController.visible); Qt.quit(); break
            }
        }
    }
}
''')
    os.environ.update(HOME=home, XDG_RUNTIME_DIR=home, XDG_CONFIG_HOME=home, XDG_DATA_HOME=home,
                      DDE_SHELL_PACKAGE_PATH=str(package.parent), DDE_SHELL_PLUGIN_PATH=str(build / "plugins"),
                      QT_QPA_PLATFORM="offscreen:configfile=" + str(screens), QT_QUICK_BACKEND="software")
    log = root / "shell.log"
    with log.open("w") as output, subprocess.Popen(
        [sys.argv[2], "-p", "org.deepin.ds.dde-apps", "-p", "org.deepin.ds.dock",
         "-d", "org.deepin.ds.dock.searchitem", "-d", "org.deepin.ds.dock.taskmanager"],
        stdout=output, stderr=subprocess.STDOUT,
    ) as shell:
        try:
            subprocess.run(["gdbus", "wait", "--session", "--timeout", "8", "org.deepin.ds.Dock"], check=True)
            subprocess.run(["gdbus", "call", "--session", "--dest", "org.deepin.ds.Dock",
                            "--object-path", "/org/deepin/ds/Dock", "--method", "org.freedesktop.DBus.Properties.Set",
                            "org.deepin.dde.Dock1", "dockDisplayScope", "<2>"], check=True)
            if shell.wait(timeout=10) != 0:
                raise RuntimeError("dde-shell failed")
            lines = log.read_text().splitlines()
            if any("launcheritem.qml" in line and "Binding loop" in line for line in lines):
                raise AssertionError("launcher binding loop")
            events = [line.split("LAUNCHER ")[1].strip() for line in lines if "LAUNCHER " in line]
            print(events)
            if events != ["0 hidden", "1 WindowedFrameApplicationWindowA", "2 WindowedFrameApplicationWindowB",
                          "3 hidden", "4 WindowedFrameApplicationWindowB", "5 FullscreenFrameApplicationWindowB",
                          "6 hidden", "7 FullscreenFrameApplicationWindowA", "8 hidden", "visible false"]:
                raise AssertionError(events)
        except Exception:
            shell.kill()
            print(log.read_text())
            raise
