// SPDX-FileCopyrightText: 2026 UnionTech Software Technology Co., Ltd.
//
// SPDX-License-Identifier: GPL-3.0-or-later

#include "launchercontroller.h"

#include <QSignalSpy>
#include <QTemporaryDir>
#include <QTest>

class TestLauncherController : public QObject
{
    Q_OBJECT

private slots:
    void frameLifetime()
    {
        QTemporaryDir config;
        QVERIFY(config.isValid());
        qputenv("XDG_CONFIG_HOME", config.path().toUtf8());

        auto &controller = LauncherController::instance();
        QSignalSpy changes(&controller, &LauncherController::loadedFramesChanged);
        QVERIFY(!controller.windowedFrameLoaded());
        QVERIFY(!controller.fullscreenFrameLoaded());

        controller.setCurrentFrame(QStringLiteral("FullscreenFrame"));
        QCOMPARE(changes.count(), 0);
        controller.setVisible(true);
        QVERIFY(controller.fullscreenFrameLoaded());
        QVERIFY(!controller.windowedFrameLoaded());

        controller.setCurrentFrame(QStringLiteral("WindowedFrame"));
        QVERIFY(controller.windowedFrameLoaded());
        QVERIFY(controller.fullscreenFrameLoaded());
        controller.setVisible(false);
        QVERIFY(controller.windowedFrameLoaded());
        QVERIFY(controller.fullscreenFrameLoaded());

        controller.setVisible(true);
        controller.setCurrentFrame(QStringLiteral("FullscreenFrame"));
        QCOMPARE(changes.count(), 2);
    }
};

QTEST_MAIN(TestLauncherController)
#include "launchercontrollertest.moc"
