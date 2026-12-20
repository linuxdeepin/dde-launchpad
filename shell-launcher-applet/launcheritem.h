// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
//
// SPDX-License-Identifier: GPL-3.0-or-later

#pragma once

#include "applet.h"
#include "dsglobal.h"

namespace dock {

class LauncherService : public DS_NAMESPACE::DAppletService
{
    Q_OBJECT
public:
    using DAppletService::DAppletService;
    bool load() override;
    bool init() override;
    void destroy() override;
    Q_PROPERTY(QObject *folderApplicationBackend READ folderApplicationBackend CONSTANT)
    QObject *folderApplicationBackend() const;

private:
    bool m_registered = false;
};

class LauncherItem : public DS_NAMESPACE::DApplet
{
    Q_OBJECT
    Q_PROPERTY(QString iconName MEMBER m_iconName NOTIFY iconNameChanged FINAL)
public:
    explicit LauncherItem(QObject *parent = nullptr);

Q_SIGNALS:
    void iconNameChanged();

private:
    QString m_iconName;
};

}
