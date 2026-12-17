// SPDX-FileCopyrightText: 2026 UnionTech Software Technology Co., Ltd.
// SPDX-License-Identifier: GPL-3.0-or-later

#include "usagepreferences.h"
#include "appsmodel.h"

#include <DConfig>
#include <QLoggingCategory>

Q_DECLARE_LOGGING_CATEGORY(logModels)

DCORE_USE_NAMESPACE

namespace {
constexpr auto UsagePreferencesKey = "usagePreferences";
constexpr auto AutoRecommendKey = "autoRecommend";

qint64 installedTime(const QModelIndex &item)
{
    return item.data(item.model()->roleNames().key("installedTime", -1)).toLongLong();
}
}

UsagePreferences &UsagePreferences::instance()
{
    static UsagePreferences preferences;
    return preferences;
}

UsagePreferences::UsagePreferences()
{
    auto *config = DConfig::create("org.deepin.dde.shell", "org.deepin.ds.launchpad", QString(), this);
    const auto keys = config->keyList();
    if (!keys.contains(UsagePreferencesKey) || !keys.contains(AutoRecommendKey)) {
        qCWarning(logModels) << "Launchpad usage preferences unavailable in DConfig, using in-memory defaults";
        return;
    }

    m_dconfig = config;
    const auto preferences = config->value(UsagePreferencesKey).toMap();
    m_pinned = preferences.value("pinned").toStringList();
    m_excluded = preferences.value("excluded").toStringList();
    m_removed = preferences.value("removed").toStringList();
    m_installTimes = preferences.value("installTimes").toMap();
    m_autoRecommend = config->value(AutoRecommendKey, true).toBool();
    connect(config, &DConfig::valueChanged, this, [this](const QString &key) {
        if (key != AutoRecommendKey)
            return;
        const bool enabled = m_dconfig->value(AutoRecommendKey, true).toBool();
        if (enabled != m_autoRecommend) {
            m_autoRecommend = enabled;
            emit changed();
        }
    });
}

void UsagePreferences::setSources(QAbstractItemModel *applications, QAbstractItemModel *folders)
{
    if (m_applications == applications && m_folders == folders)
        return;
    for (auto model : {m_applications, m_folders}) {
        if (model)
            disconnect(model, nullptr, this, nullptr);
    }
    m_applications = applications;
    m_folders = folders;
    // Track the underlying inventory, including hidden apps and rows waiting for icons.
    for (auto model : {applications, folders}) {
        connect(model, &QAbstractItemModel::rowsRemoved, this, &UsagePreferences::reconcile);
        connect(model, &QAbstractItemModel::modelReset, this, &UsagePreferences::reconcile);
    }
    const int installedTimeRole = applications->roleNames().key("installedTime", -1);
    connect(applications, &QAbstractItemModel::dataChanged, this,
            [this, installedTimeRole](const QModelIndex &, const QModelIndex &, const QList<int> &roles) {
        if (roles.isEmpty() || roles.contains(installedTimeRole))
            reconcile();
    });
    connect(&AppsModel::instance(), &AppsModel::readyChanged, this, &UsagePreferences::reconcile, Qt::UniqueConnection);
    reconcile();
}

QModelIndex UsagePreferences::findItem(const QString &id) const
{
    const auto model = id.startsWith("internal/folders/") ? m_folders : m_applications;
    if (!model || id.isEmpty() || !model->rowCount())
        return {};
    const int role = model->roleNames().key("desktopId", -1);
    return model->match(model->index(0, 0), role, id, 1, Qt::MatchExactly).value(0);
}

void UsagePreferences::reconcile()
{
    if (!AppsModel::instance().ready() || !m_applications || !m_folders)
        return;

    // A different installation timestamp also catches reinstalls while the shell was down.
    bool dirty = false;
    for (const auto &id : m_installTimes.keys()) {
        const auto item = findItem(id);
        if (item.isValid() && installedTime(item) == m_installTimes.value(id).toLongLong())
            continue;
        m_pinned.removeAll(id);
        m_excluded.removeAll(id);
        m_removed.removeAll(id);
        m_installTimes.remove(id);
        dirty = true;
    }
    if (dirty)
        save();
}

bool UsagePreferences::canRecommend(const QString &id) const
{
    return m_autoRecommend && !id.startsWith("internal/folders/") && !m_excluded.contains(id);
}

bool UsagePreferences::showInRecent(const QString &id) const
{
    return !m_removed.contains(id) && !m_pinned.contains(id);
}

void UsagePreferences::setAutoRecommend(bool enabled)
{
    if (enabled == m_autoRecommend)
        return;
    m_autoRecommend = enabled;
    if (m_dconfig)
        m_dconfig->setValue(AutoRecommendKey, enabled);
    emit changed();
}

void UsagePreferences::setPinned(const QString &id, bool pinned)
{
    if (m_pinned.contains(id) == pinned)
        return;
    if (pinned) {
        const auto item = findItem(id);
        if (!item.isValid())
            return;
        m_pinned.append(id);
        m_installTimes.insert(id, installedTime(item));
        if (AppsModel::isRecentInstallation(installedTime(item)) && !m_removed.contains(id))
            m_removed.append(id);
    } else {
        m_pinned.removeAll(id);
        if (!m_excluded.contains(id) && !m_removed.contains(id))
            m_installTimes.remove(id);
    }
    save();
}

void UsagePreferences::movePin(const QString &id, const QString &target, bool before)
{
    const int from = m_pinned.indexOf(id);
    const int to = m_pinned.indexOf(target);
    if (from < 0 || to < 0 || from == to)
        return;
    int destination = to + (before ? 0 : 1);
    if (from < destination)
        --destination;
    destination = qBound(0, destination, m_pinned.size() - 1);
    if (from == destination)
        return;
    m_pinned.move(from, destination);
    save();
}

void UsagePreferences::dontRecommend(const QString &id)
{
    const auto item = findItem(id);
    if (!item.isValid() || m_pinned.contains(id) || !canRecommend(id))
        return;
    m_excluded.append(id);
    m_installTimes.insert(id, installedTime(item));
    save();
}

void UsagePreferences::removeRecent(const QString &id)
{
    const auto item = findItem(id);
    if (!item.isValid() || !showInRecent(id))
        return;
    m_removed.append(id);
    m_installTimes.insert(id, installedTime(item));
    save();
}

void UsagePreferences::save()
{
    if (m_dconfig) {
        // Keep the item lists and their installation timestamps in sync in one write.
        m_dconfig->setValue(UsagePreferencesKey, QVariantMap {
            { "pinned", m_pinned },
            { "excluded", m_excluded },
            { "removed", m_removed },
            { "installTimes", m_installTimes },
        });
    }
    emit changed();
}
