// SPDX-FileCopyrightText: 2026 UnionTech Software Technology Co., Ltd.
//
// SPDX-License-Identifier: GPL-3.0-or-later

#include <QTest>
#include <QStandardItem>
#include <QStandardItemModel>
#include <QDateTime>
#include <QStandardPaths>

#include "appsmodel.h"

#include "recentlyinstalledproxymodel.h"

namespace {

constexpr int NameRole = AppsModel::NameRole;
constexpr int InstalledTimeRole = AppsModel::InstalledTimeRole;
constexpr int DesktopIdRole = AppsModel::DesktopIdRole;
}

class TestRecentlyInstalledProxyModel : public QObject
{
    Q_OBJECT
private slots:
    void filtersAndSortsByInstalledTime();
    void ascendingOrder();
    void componentCompleteSortsDescending();
};

static QStandardItem *makeApp(const QString &name, qint64 installed, qint64 launched)
{
    auto item = new QStandardItem;
    item->setData(name, NameRole);
    item->setData(name + QStringLiteral(".desktop"), DesktopIdRole);
    item->setData(installed, InstalledTimeRole);
    item->setData(launched, AppsModel::LastLaunchedTimeRole);
    return item;
}

static void populateSource(QStandardItemModel &source)
{
    const qint64 now = QDateTime::currentMSecsSinceEpoch();
    source.setItemRoleNames({
        {NameRole, QByteArrayLiteral("name")},
        {DesktopIdRole, QByteArrayLiteral("desktopId")},
        {InstalledTimeRole, QByteArrayLiteral("installedTime")},
        {AppsModel::LastLaunchedTimeRole, QByteArrayLiteral("lastLaunchedTime")},
    });
    source.appendRow(makeApp(QStringLiteral("A"), now - 3000, 0)); // newest range, never launched
    source.appendRow(makeApp(QStringLiteral("B"), now - 2000, 0));
    source.appendRow(makeApp(QStringLiteral("C"), now - 1000, now)); // opening an app does not remove it
    source.appendRow(makeApp(QStringLiteral("D"), 0, 0));
    source.appendRow(makeApp(QStringLiteral("E"), now - 168LL * 60 * 60 * 1000 - 1, 0)); // expired
}

// the role members are intentionally not initialized by the constructor,
// so they must be set before any filtering/sorting happens. The readback
// QCOMPAREs guard against a silent drift of the Q_PROPERTY name (a wrong
// name would make property() return an invalid variant -> toInt()==0).
static void configureProxy(RecentlyInstalledProxyModel &proxy, QStandardItemModel &source)
{
    proxy.setProperty("installedTimeRole", InstalledTimeRole);
    QCOMPARE(proxy.property("installedTimeRole").toInt(), InstalledTimeRole);
    proxy.setSourceModel(&source);
}

void TestRecentlyInstalledProxyModel::filtersAndSortsByInstalledTime()
{
    QStandardItemModel source;
    populateSource(source);

    RecentlyInstalledProxyModel proxy;
    configureProxy(proxy, source);
    proxy.sort(0, Qt::DescendingOrder);

    QCOMPARE(proxy.rowCount(), 3);
    QCOMPARE(proxy.data(proxy.index(0, 0), NameRole).toString(), QStringLiteral("C"));
    QCOMPARE(proxy.data(proxy.index(1, 0), NameRole).toString(), QStringLiteral("B"));
    QCOMPARE(proxy.data(proxy.index(2, 0), NameRole).toString(), QStringLiteral("A"));
}

void TestRecentlyInstalledProxyModel::ascendingOrder()
{
    QStandardItemModel source;
    populateSource(source);

    RecentlyInstalledProxyModel proxy;
    configureProxy(proxy, source);
    proxy.sort(0, Qt::AscendingOrder);

    QCOMPARE(proxy.rowCount(), 3);
    QCOMPARE(proxy.data(proxy.index(0, 0), NameRole).toString(), QStringLiteral("A"));
    QCOMPARE(proxy.data(proxy.index(1, 0), NameRole).toString(), QStringLiteral("B"));
    QCOMPARE(proxy.data(proxy.index(2, 0), NameRole).toString(), QStringLiteral("C"));
}

void TestRecentlyInstalledProxyModel::componentCompleteSortsDescending()
{
    QStandardItemModel source;
    populateSource(source);

    RecentlyInstalledProxyModel proxy;
    configureProxy(proxy, source);
    // componentComplete() is what QML calls once the declarative object is ready;
    // it issues sort(0, Qt::DescendingOrder), i.e. newest installed first.
    proxy.componentComplete();

    QCOMPARE(proxy.rowCount(), 3);
    QCOMPARE(proxy.data(proxy.index(0, 0), NameRole).toString(), QStringLiteral("C"));
    QCOMPARE(proxy.data(proxy.index(1, 0), NameRole).toString(), QStringLiteral("B"));
    QCOMPARE(proxy.data(proxy.index(2, 0), NameRole).toString(), QStringLiteral("A"));
}

QTEST_MAIN(TestRecentlyInstalledProxyModel)
#include "recentlyinstalledproxymodeltest.moc"
