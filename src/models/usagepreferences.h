// SPDX-FileCopyrightText: 2026 UnionTech Software Technology Co., Ltd.
// SPDX-License-Identifier: GPL-3.0-or-later

#pragma once

#include <QAbstractItemModel>
#include <QPointer>
#include <QQmlEngine>

namespace Dtk::Core {
class DConfig;
}

class UsagePreferences : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(UsagePreferences)
    QML_SINGLETON
    Q_PROPERTY(QStringList pinned READ pinned NOTIFY changed FINAL)
    Q_PROPERTY(bool autoRecommend READ autoRecommend WRITE setAutoRecommend NOTIFY changed FINAL)

public:
    static UsagePreferences &instance();
    static UsagePreferences *create(QQmlEngine *, QJSEngine *)
    {
        auto *preferences = &instance();
        QQmlEngine::setObjectOwnership(preferences, QQmlEngine::CppOwnership);
        return preferences;
    }

    void setSources(QAbstractItemModel *applications, QAbstractItemModel *folders);
    const QStringList &pinned() const { return m_pinned; }
    bool autoRecommend() const { return m_autoRecommend; }
    bool canRecommend(const QString &id) const;
    bool showInRecent(const QString &id) const;
    void setAutoRecommend(bool enabled);
    Q_INVOKABLE void setPinned(const QString &id, bool pinned);
    Q_INVOKABLE void movePin(const QString &id, const QString &target, bool before = false);
    Q_INVOKABLE void dontRecommend(const QString &id);
    Q_INVOKABLE void removeRecent(const QString &id);

signals:
    void changed();

private:
    UsagePreferences();
    void reconcile();
    void save();
    QModelIndex findItem(const QString &id) const;

    Dtk::Core::DConfig *m_dconfig = nullptr;
    QPointer<QAbstractItemModel> m_applications;
    QPointer<QAbstractItemModel> m_folders;
    QStringList m_pinned;
    QStringList m_excluded;
    QStringList m_removed;
    QVariantMap m_installTimes;
    bool m_autoRecommend = true;
};
