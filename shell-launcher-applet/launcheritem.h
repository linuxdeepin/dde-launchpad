// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
//
// SPDX-License-Identifier: GPL-3.0-or-later

#pragma once

#include "applet.h"
#include "dsglobal.h"
#include <QPointer>
#include <QWindow>
#include <QScreen>

namespace dock {

class LauncherItem;
class LauncherService : public DS_NAMESPACE::DAppletService
{
    Q_OBJECT
public:
    using DAppletService::DAppletService;
    bool load() override;
    bool init() override;
    void destroy() override;
    void toggle(LauncherItem *button);
    void remember(LauncherItem *button);
    void release(LauncherItem *button);
    LauncherItem *source() const;

Q_SIGNALS:
    void sourceChanged();

private:
    void onVisibleChanged(bool visible);
    LauncherItem *preferredButton() const;
    bool bind(LauncherItem *button);
    QPointer<LauncherItem> m_source;
    QPointer<QScreen> m_lastScreen;
    QPointer<QObject> m_host;
    bool m_registered = false;
};

class LauncherItem : public DS_NAMESPACE::DApplet
{
    Q_OBJECT
    Q_PROPERTY(bool launcherActive READ launcherActive NOTIFY launcherActiveChanged)
    Q_PROPERTY(QObject *folderApplicationBackend READ folderApplicationBackend CONSTANT)
    Q_PROPERTY(QString iconName MEMBER m_iconName NOTIFY iconNameChanged FINAL)
public:
    explicit LauncherItem(QObject *parent = nullptr);
    QObject *folderApplicationBackend() const;
    bool init() override;
    bool launcherActive() const;
    Q_INVOKABLE void toggle();
    Q_INVOKABLE void shown(QWindow *frame);

Q_SIGNALS:
    void launcherActiveChanged();
    void iconNameChanged();

private:
    QString m_iconName;
};

}
