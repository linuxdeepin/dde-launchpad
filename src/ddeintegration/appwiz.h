// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
//
// SPDX-License-Identifier: GPL-3.0-or-later

#pragma once

#include <QObject>
#include <QStringList>
#include <QVariant>

#include <functional>

class __DaemonLauncher1;
class AppWiz : public QObject
{
    Q_OBJECT

public:
    explicit AppWiz(QObject *parent = nullptr);
    ~AppWiz();

    void requestUninstall(const QString & desktopFileFullPath);
    void legacyRequestUninstall(const QString & desktopFileFullPath);

private:
    bool isDaemonLauncherAvailable() const;

    void uninstallViaPackageKit(const QString & desktopFileFullPath);
    void startPackageKitResolve();
    void startPackageKitRemove();
    void createPackageKitTransaction(const std::function<void ()> & onCreated);
    void callPackageKitTransactionMethod(const QString & method, const QVariantList & args);
    bool connectPackageKitTransactionSignals();
    void disconnectPackageKitTransactionSignals();
    void resetPackageKitTransaction();

    void updateCurrentWallpaperBlurhash();

    __DaemonLauncher1 * m_dbusDaemonLauncherIface;

    bool m_packageKitActive = false;
    bool m_packageKitRemoving = false;
    QString m_packageKitTransactionPath;
    QString m_packageKitPackageName;
    QStringList m_packageKitResolvedIds;

private Q_SLOTS:
    void onPackageKitPackage(uint info, const QString & packageId, const QString & summary);
    void onPackageKitFinished(uint exitStatus, uint runtime);
    void onPackageKitErrorCode(uint code, const QString & details);
    void onPackageKitDestroy();
};
