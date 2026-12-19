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
                property Window dockWindow: first
                Window { id: first; x: 0; y: 1010; width: 1920; height: 70; screen: Qt.application.screens[0] }
                Window { id: second; x: 1920; y: 650; width: 1280; height: 70; screen: Qt.application.screens[1] }
                property point itemPos: Qt.point(10, 10)
                property int reports: 0
                function reportShown(frame) { if (frame.visible) ++reports }
                function moveToSecond() { dockWindow = second }
                LauncherHost { sourceButton: parent }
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
        QTRY_VERIFY(button->property("reports").toInt() > 0);
        QCOMPARE(frame->screen(), qApp->screens().first());
        const int reports = button->property("reports").toInt();
        QVERIFY(QMetaObject::invokeMethod(button.data(), "moveToSecond"));
        QTRY_VERIFY(button->property("reports").toInt() > reports);
        QCOMPARE(windows(), QList<QWindow *>{frame});
        QCOMPARE(frame->screen(), qApp->screens().last());
        QVERIFY(frame->screen()->geometry().contains(frame->geometry().center()));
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
