// SPDX-FileCopyrightText: 2026 UnionTech Software Technology Co., Ltd.
//
// SPDX-License-Identifier: GPL-3.0-or-later

#include "launchercontroller.h"

#include <QSignalSpy>
#include <QTemporaryDir>
#include <QTest>
#include <QTimer>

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
        QSignalSpy changes(&controller, &LauncherController::loadedFrameChanged);
        QVERIFY(controller.loadedFrame().isEmpty());

        controller.setVisible(true);
        QCOMPARE(controller.loadedFrame(), QStringLiteral("WindowedFrame"));
        controller.setVisible(false);
        QCOMPARE(controller.loadedFrame(), QStringLiteral("WindowedFrame"));

        QTimer *unloadTimer = nullptr;
        for (auto timer : controller.findChildren<QTimer *>()) {
            if (timer->isActive() && timer->interval() == 60000)
                unloadTimer = timer;
        }
        QVERIFY(unloadTimer);
        controller.setVisible(true);
        QVERIFY(!unloadTimer->isActive());
        QCOMPARE(changes.count(), 1);

        controller.setCurrentFrame(QStringLiteral("LegacyFrame"));
        QCOMPARE(controller.currentFrame(), QStringLiteral("FullscreenFrame"));
        QCOMPARE(controller.loadedFrame(), QStringLiteral("FullscreenFrame"));
        controller.setVisible(false);
        QVERIFY(unloadTimer->isActive());
        unloadTimer->setInterval(1);
        QTRY_VERIFY(controller.loadedFrame().isEmpty());

        controller.setVisible(true);
        QCOMPARE(controller.loadedFrame(), QStringLiteral("FullscreenFrame"));
        controller.setVisible(false);
        controller.setCurrentFrame(QStringLiteral("WindowedFrame"));
        QVERIFY(controller.loadedFrame().isEmpty());
    }
};

QTEST_MAIN(TestLauncherController)
#include "launchercontrollertest.moc"
