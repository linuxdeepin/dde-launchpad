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
        QQmlComponent component(&engine, QUrl::fromLocalFile(QFINDTESTDATA("LauncherHostFixture.qml")));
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
        QPointer<QWindow> first = windows().first();
        QTRY_COMPARE(button->property("last").toString(), QStringLiteral("A"));
        QCOMPARE(first->screen(), qApp->screens().first());
        QVERIFY(QMetaObject::invokeMethod(button.data(), "clickSecond"));
        QTRY_COMPARE(button->property("last").toString(), QStringLiteral("B"));
        QTRY_COMPARE(windows().size(), 1);
        auto frame = windows().first();
        QVERIFY(first && !first->isVisible());
        QVERIFY(first != frame);
        QCOMPARE(first->screen(), qApp->screens().first());
        QCOMPARE(frame->screen(), qApp->screens().last());
        auto value = [&](const char *key) { return button->property(key).toInt(); };
        const int gap = value("gap");
        QCOMPARE(value("leftMargin"), 85);
        QCOMPARE(value("bottomMargin"), 70 + gap);
        QVERIFY(button->property("anchoredBottom").toBool());
        QVERIFY(QMetaObject::invokeMethod(button.data(), "moveSecond"));
        QCOMPARE(value("leftMargin"), 110);
        QVERIFY(QMetaObject::invokeMethod(button.data(), "moveFirst"));
        QCOMPARE(value("leftMargin"), 110);
        const int width = frame->screen()->geometry().width();
        QVERIFY(QMetaObject::invokeMethod(button.data(), "centerSecond"));
        QCOMPARE(value("leftMargin"), (width - 400) / 2 + 110);
        QVERIFY(QMetaObject::invokeMethod(button.data(), "rightSecond"));
        QCOMPARE(value("topMargin"), 75);
        QCOMPARE(value("rightMargin"), 48 + gap);
        QVERIFY(button->property("anchoredRight").toBool());
        QVERIFY(!button->property("anchoredBottom").toBool());
        QCOMPARE(value("bottomMargin"), 0);
        QVERIFY(QMetaObject::invokeMethod(button.data(), "leftSecond"));
        QCOMPARE(value("leftMargin"), 48 + gap);
        QCOMPARE(value("rightMargin"), 0);
        QVERIFY(!button->property("anchoredRight").toBool());
        QVERIFY(QMetaObject::invokeMethod(button.data(), "topSecond"));
        QCOMPARE(value("topMargin"), gap);
        QCOMPARE(value("leftMargin"), width - frame->width() - gap);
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
        QTRY_COMPARE(windows(), QList<QWindow *>{first.data()});
        QCOMPARE(first->screen(), qApp->screens().first());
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
