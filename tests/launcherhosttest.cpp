// SPDX-FileCopyrightText: 2026 UnionTech Software Technology Co., Ltd.
//
// SPDX-License-Identifier: GPL-3.0-or-later

#include "../launchercontroller.h"

#include <QApplication>
#include <QQmlComponent>
#include <QQuickWindow>
#include <QScreen>
#include <QtTest>

class LauncherHostTest : public QObject
{
    Q_OBJECT
private Q_SLOTS:
    void switchOutput()
    {
        QCOMPARE(qApp->screens().size(), 2);
        auto &controller = LauncherController::instance();
        controller.setCurrentFrame("WindowedFrame");
        QQmlEngine engine;
        QQmlComponent component(&engine);
        component.setData(R"(
            import QtQuick
            Item {
                LauncherService { id: service }
                Window { id: first; x: 0; y: 1010; width: 1920; height: 70; screen: Qt.application.screens[0] }
                Window { id: second; x: 1920; y: 650; width: 1280; height: 70; screen: Qt.application.screens[1] }
                Item {
                    id: a
                    property Window rootObject: first
                    readonly property var dockScreen: rootObject.screen
                    property int position: 2
                    property bool primary: true
                    property point itemPos: Qt.point(10, 10)
                }
                Item {
                    id: b
                    property Window rootObject: second
                    readonly property var dockScreen: rootObject.screen
                    property int position: 2
                    property bool primary: false
                    property point itemPos: Qt.point(10, 10)
                }
                Component.onCompleted: {
                    service.attach(a, a)
                    service.attach(b, b)
                }
                property string last: service.lastOutput ? service.lastOutput.name : ""
                function clickSecond() { service.toggle(b) }
                function removeSecond() { service.detach(b) }
            })", QUrl::fromLocalFile(QStringLiteral(HOST_DIR "/test.qml")));
        QScopedPointer<QObject> button(component.create());
        QVERIFY2(button, qPrintable(component.errorString()));
        auto windows = [] {
            QList<QWindow *> result;
            for (auto window : qApp->topLevelWindows()) {
                if (window->isVisible())
                    result.append(window);
            }
            return result;
        };
        controller.setVisible(true);
        QTRY_COMPARE(windows().size(), 1);
        auto frame = windows().first();
        QTRY_COMPARE(button->property("last").toString(), QStringLiteral("A"));
        QCOMPARE(frame->screen(), qApp->screens().first());
        QVERIFY(QMetaObject::invokeMethod(button.data(), "clickSecond"));
        QTRY_COMPARE(button->property("last").toString(), QStringLiteral("B"));
        QCOMPARE(windows(), QList<QWindow *>{frame});
        QCOMPARE(frame->screen(), qApp->screens().last());
        QVERIFY(frame->screen()->geometry().contains(frame->geometry().center()));
        QVERIFY(QMetaObject::invokeMethod(button.data(), "clickSecond"));
        QTRY_VERIFY(windows().isEmpty());
        controller.setVisible(true);
        QTRY_COMPARE(windows(), QList<QWindow *>{frame});
        QTRY_COMPARE(frame->screen(), qApp->screens().last());
        QVERIFY(QMetaObject::invokeMethod(button.data(), "removeSecond"));
        QTRY_VERIFY(windows().isEmpty());
        // A late click from a retired panel must not open the primary panel.
        QVERIFY(QMetaObject::invokeMethod(button.data(), "clickSecond"));
        QVERIFY(windows().isEmpty());
        QVERIFY(!controller.visible());
        controller.setVisible(true);
        QTRY_COMPARE(windows(), QList<QWindow *>{frame});
        QTRY_COMPARE(frame->screen(), qApp->screens().first());
        controller.setVisible(false);
        QTRY_VERIFY(windows().isEmpty());
    }
};

int main(int argc, char **argv)
{
    QTemporaryDir dir;
    QFile screens(dir.filePath("screens.json"));
    if (!dir.isValid() || !screens.open(QIODevice::WriteOnly))
        return 1;
    screens.write(R"({"screens":[{"name":"A","x":0,"y":0,"width":1920,"height":1080},
                                {"name":"B","x":1920,"y":0,"width":1280,"height":720}]})");
    screens.close();
    for (auto key : {"HOME", "XDG_RUNTIME_DIR", "XDG_CONFIG_HOME", "XDG_CACHE_HOME", "XDG_DATA_HOME"})
        qputenv(key, dir.path().toUtf8());
    qputenv("QT_QPA_PLATFORM", "offscreen:configfile=" + screens.fileName().toUtf8());
    qputenv("QT_QUICK_BACKEND", "software");
    QApplication app(argc, argv);
    LauncherHostTest test;
    return QTest::qExec(&test, argc, argv);
}

#include "launcherhosttest.moc"
