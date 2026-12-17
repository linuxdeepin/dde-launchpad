// SPDX-FileCopyrightText: 2024-2026 UnionTech Software Technology Co., Ltd.
//
// SPDX-License-Identifier: GPL-3.0-or-later

#include "frequentlyusedproxymodel.h"
#include "appsmodel.h"
#include "usagepreferences.h"

#include <QDebug>
#include <DConfig>
#include <QLoggingCategory>

Q_DECLARE_LOGGING_CATEGORY(logModels)

DCORE_USE_NAMESPACE

FrequentlyUsedProxyModel::FrequentlyUsedProxyModel(QObject *parent)
    : QSortFilterProxyModel(parent)
    , m_desktopIdRole(AppsModel::DesktopIdRole)
    , m_launchedTimesRole(AppsModel::LaunchedTimesRole)
    , m_lastLaunchedTimeRole(AppsModel::LastLaunchedTimeRole)
{
    QScopedPointer<DConfig> dconfig(DConfig::create("org.deepin.dde.shell", "org.deepin.ds.launchpad"));
    // lower priority is higher.
    m_frequentlyUsedAppIdList = dconfig->value("frequentlyUsedAppIdList").toStringList();
    qCDebug(logModels) << "Fetched frequentlyUsed app list by DConfig" << m_frequentlyUsedAppIdList;
    std::reverse(m_frequentlyUsedAppIdList.begin(), m_frequentlyUsedAppIdList.end());

    connect(&UsagePreferences::instance(), &UsagePreferences::changed, this, &FrequentlyUsedProxyModel::invalidate);
    connect(this, &QAbstractProxyModel::sourceModelChanged, this, [=](){
        sort(0, Qt::DescendingOrder);
    });
    
    qCInfo(logModels) << "FrequentlyUsedProxyModel initialized";
}

bool FrequentlyUsedProxyModel::filterAcceptsRow(int sourceRow, const QModelIndex &sourceParent) const
{
    QModelIndex modelIndex = this->sourceModel()->index(sourceRow, 0, sourceParent);
    const auto &preferences = UsagePreferences::instance();
    const auto id = modelIndex.data(m_desktopIdRole).toString();
    return preferences.pinned().contains(id)
            || (preferences.canRecommend(id) && !inRecentlyInstalledModel(modelIndex));
}

bool FrequentlyUsedProxyModel::lessThan(const QModelIndex &sourceLeft, const QModelIndex &sourceRight) const
{
    const auto &pins = UsagePreferences::instance().pinned();
    if (!pins.isEmpty()) {
        const auto leftPin = pins.indexOf(sourceLeft.data(m_desktopIdRole).toString());
        const auto rightPin = pins.indexOf(sourceRight.data(m_desktopIdRole).toString());
        if (leftPin >= 0 || rightPin >= 0) {
            if (leftPin < 0 || rightPin < 0)
                return leftPin < 0;
            return leftPin > rightPin; // The proxy sorts descending.
        }
    }
    const auto leftLaunchedTimes = sourceLeft.data(m_launchedTimesRole).toLongLong();
    const auto rightLaunchedTimes = sourceRight.data(m_launchedTimesRole).toLongLong();

    if (leftLaunchedTimes != rightLaunchedTimes)
        return leftLaunchedTimes < rightLaunchedTimes;

    // Only compare lastLaunchedTime when LaunchedTimes is not zero (
    // maybe the app is auto-start instead of by-user).
    if (leftLaunchedTimes != 0 && rightLaunchedTimes != 0) {
        const auto leftLastLaunchedTime = sourceLeft.data(m_lastLaunchedTimeRole).toLongLong();
        const auto rightLastLaunchedTimes = sourceRight.data(m_lastLaunchedTimeRole).toLongLong();
        if (leftLastLaunchedTime != rightLastLaunchedTimes)
            return leftLastLaunchedTime < rightLastLaunchedTimes;
    }

    return lessThenByFrequentlyUsed(sourceLeft, sourceRight);
}

QAbstractItemModel *FrequentlyUsedProxyModel::recentlyInstalledModel() const
{
    return m_recentlyInstalledModel;
}

void FrequentlyUsedProxyModel::setRecentlyInstalledModel(QAbstractItemModel *newRecentlyInstalledModel)
{
    if (m_recentlyInstalledModel == newRecentlyInstalledModel) {
        qCDebug(logModels) << "Same model, skipping";
        return;
    }

    static const struct {
        const char *signalName;
        const char *slotName;
    } connectionTable[] = {
        { SIGNAL(rowsInserted(QModelIndex,int,int)), SLOT(invalidate()) },
        { SIGNAL(rowsRemoved(QModelIndex,int,int)), SLOT(invalidate()) },
        { SIGNAL(layoutChanged()), SLOT(invalidate()) },
        { SIGNAL(modelReset()), SLOT(invalidate()) },
    };

    if (m_recentlyInstalledModel) {
        for (const auto &c : connectionTable)
            disconnect(m_recentlyInstalledModel, c.signalName, this, c.slotName);
    }

    m_recentlyInstalledModel = newRecentlyInstalledModel;

    if (m_recentlyInstalledModel) {
        for (const auto &c : connectionTable) {
            connect(m_recentlyInstalledModel, c.signalName, this, c.slotName);
        }
    }
    invalidate();

    emit recentlyInstalledModelChanged();
}

void FrequentlyUsedProxyModel::classBegin()
{
    qCDebug(logModels) << "FrequentlyUsedProxyModel class begin";
}

void FrequentlyUsedProxyModel::componentComplete()
{
    sort(0, Qt::DescendingOrder);
}

bool FrequentlyUsedProxyModel::inRecentlyInstalledModel(const QModelIndex &index) const
{
    if (!m_recentlyInstalledModel) {
        qCDebug(logModels) << "No recently installed model, returning false";
        return false;
    }

    const auto desktopId = index.data(m_desktopIdRole).toString();

    const auto targetModel = m_recentlyInstalledModel;
    for (int i = 0; i < targetModel->rowCount(); i++) {
        const auto id = targetModel->data(targetModel->index(i, 0), m_desktopIdRole).toString();
        if (id == desktopId)
            return true;
    }
    return false;
}

bool FrequentlyUsedProxyModel::lessThenByFrequentlyUsed(const QModelIndex &sourceLeft, const QModelIndex &sourceRight) const
{
    const auto leftId = AppsModel::normalizedDesktopId(sourceLeft.data(m_desktopIdRole).toString());
    const auto rightId = AppsModel::normalizedDesktopId(sourceRight.data(m_desktopIdRole).toString());
    const auto leftInFrequentlyUsed = m_frequentlyUsedAppIdList.indexOf(leftId);
    const auto rightInFrequentlyUsed = m_frequentlyUsedAppIdList.indexOf(rightId);
    return leftInFrequentlyUsed < rightInFrequentlyUsed;
}
