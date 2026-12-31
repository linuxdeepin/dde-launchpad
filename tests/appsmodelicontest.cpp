// SPDX-FileCopyrightText: 2026 UnionTech Software Technology Co., Ltd.
// SPDX-License-Identifier: GPL-3.0-or-later

#include <QFile>
#include <QSignalSpy>
#include <QStandardItemModel>
#include <QStandardItem>
#include <QTest>
#include <QTemporaryDir>
#include <QUrl>

#include "appsmodel.h"
#include "../src/ddeintegration/appmgr.h"

namespace {
enum SourceRoles {
    SourceDesktopIdRole = Qt::UserRole + 1,
    SourceNameRole,
    SourceDefaultNameRole,
    SourceIconNameRole,
    SourceNoDisplayRole,
};
}

class TestAppsModelIcon : public QObject
{
    Q_OBJECT

private slots:
    void initTestCase();
    void cleanupTestCase();
    void nameChangesPreserveRoleOrderAndUniqueness();
    void existingRowDefersUnresolvedIconUpdate();
    void existingRowUpdatesWhenNewIconIsAlreadyResolvable();
    void batchInsertFiltersHiddenRows();

private:
    QTemporaryDir m_tmpDir;
    QStandardItemModel m_sourceModel;
    QStandardItem *m_item = nullptr;
    QString m_desktopId;
    QString m_oldIconPath;
    QString m_newIconPath;
};

void TestAppsModelIcon::initTestCase()
{
    QVERIFY(m_tmpDir.isValid());
    m_desktopId = QStringLiteral("test.icon-update");
    m_oldIconPath = m_tmpDir.filePath(QStringLiteral("old-icon.png"));
    m_newIconPath = m_tmpDir.filePath(QStringLiteral("new-icon.png"));
    QFile oldIcon(m_oldIconPath);
    QVERIFY(oldIcon.open(QIODevice::WriteOnly));
    oldIcon.write("old");
    oldIcon.close();

    m_sourceModel.setItemRoleNames({
        { SourceDesktopIdRole, QByteArrayLiteral("desktopId") },
        { SourceNameRole, QByteArrayLiteral("name") },
        { SourceDefaultNameRole, QByteArrayLiteral("defaultName") },
        { SourceIconNameRole, QByteArrayLiteral("iconName") },
        { SourceNoDisplayRole, QByteArrayLiteral("noDisplay") },
    });

    m_item = new QStandardItem;
    m_item->setData(m_desktopId, SourceDesktopIdRole);
    m_item->setData(QStringLiteral("Test App"), SourceNameRole);
    m_item->setData(m_oldIconPath, SourceIconNameRole);
    m_item->setData(false, SourceNoDisplayRole);
    m_sourceModel.appendRow(m_item);

    AppsModel::instance().setSourceModel(&m_sourceModel);
    AppsModel::instance().setReady(true);
}

void TestAppsModelIcon::cleanupTestCase()
{
    AppsModel::instance().setSourceModel(nullptr);
    AppMgr::instance()->clearPendingAppItems();
}

void TestAppsModelIcon::nameChangesPreserveRoleOrderAndUniqueness()
{
    QSignalSpy spy(&AppsModel::instance(), &QAbstractItemModel::dataChanged);
    const auto index = m_item->index();
    Q_EMIT m_sourceModel.dataChanged(index, index, { SourceNameRole, SourceDefaultNameRole, SourceNameRole });
    QCOMPARE(spy.count(), 1);
    QCOMPARE(spy.takeFirst().at(2).value<QList<int>>(),
             QList<int>({ AppsModel::NameRole, Qt::DisplayRole, AppsModel::TransliteratedRole, AppsModel::AllTransliteratedRole }));

    Q_EMIT m_sourceModel.dataChanged(index, index, { SourceNameRole });
    QCOMPARE(spy.count(), 1);
    QCOMPARE(spy.takeFirst().at(2).value<QList<int>>(),
             QList<int>({ Qt::DisplayRole, AppsModel::NameRole, AppsModel::TransliteratedRole, AppsModel::AllTransliteratedRole }));
}

void TestAppsModelIcon::existingRowDefersUnresolvedIconUpdate()
{
    auto &apps = AppsModel::instance();
    QCOMPARE(apps.rowCount(), 1);

    const QString oldIconUrl = QUrl::fromLocalFile(m_oldIconPath).toString();
    QCOMPARE(apps.index(0, 0).data(AppsModel::IconNameRole).toString(), oldIconUrl);

    QFile::remove(m_newIconPath);
    QSignalSpy dataChangedSpy(&apps, &QAbstractItemModel::dataChanged);

    m_item->setData(m_newIconPath, SourceIconNameRole);

    // The new icon does not exist yet: keep exposing the old icon name and
    // wait for the icon to become resolvable.
    QCOMPARE(apps.rowCount(), 1);
    QCOMPARE(apps.index(0, 0).data(AppsModel::IconNameRole).toString(), oldIconUrl);
    QVERIFY(AppMgr::instance()->isPendingAppItem(m_desktopId + QStringLiteral(".desktop")));
    QCOMPARE(dataChangedSpy.count(), 0);

    QFile newIcon(m_newIconPath);
    QVERIFY(newIcon.open(QIODevice::WriteOnly));
    newIcon.write("new");
    newIcon.close();

    QVERIFY(QMetaObject::invokeMethod(AppMgr::instance(),
                                      "checkPendingAppItems",
                                      Qt::DirectConnection));

    const QString newIconUrl = QUrl::fromLocalFile(m_newIconPath).toString();
    QCOMPARE(apps.index(0, 0).data(AppsModel::IconNameRole).toString(), newIconUrl);
    QVERIFY(!AppMgr::instance()->isPendingAppItem(m_desktopId + QStringLiteral(".desktop")));
    QVERIFY(!dataChangedSpy.isEmpty());
    const auto roles = dataChangedSpy.takeLast().at(2).value<QList<int>>();
    QVERIFY(roles.contains(AppsModel::IconNameRole));
}

void TestAppsModelIcon::existingRowUpdatesWhenNewIconIsAlreadyResolvable()
{
    auto &apps = AppsModel::instance();
    const QString anotherIconPath = m_tmpDir.filePath(QStringLiteral("another-icon.png"));
    QFile anotherIcon(anotherIconPath);
    QVERIFY(anotherIcon.open(QIODevice::WriteOnly));
    anotherIcon.write("another");
    anotherIcon.close();

    QSignalSpy dataChangedSpy(&apps, &QAbstractItemModel::dataChanged);
    m_item->setData(anotherIconPath, SourceIconNameRole);

    QCOMPARE(apps.index(0, 0).data(AppsModel::IconNameRole).toString(),
             QUrl::fromLocalFile(anotherIconPath).toString());
    QVERIFY(!AppMgr::instance()->isPendingAppItem(m_desktopId + QStringLiteral(".desktop")));
    QVERIFY(!dataChangedSpy.isEmpty());
    const auto roles = dataChangedSpy.takeLast().at(2).value<QList<int>>();
    QVERIFY(roles.contains(AppsModel::IconNameRole));
}

void TestAppsModelIcon::batchInsertFiltersHiddenRows()
{
    auto &apps = AppsModel::instance();
    QSignalSpy spy(&apps, &QAbstractItemModel::rowsInserted);
    QList<QStandardItem *> items;
    for (int i = 0; i < 3; ++i) {
        auto *item = new QStandardItem;
        item->setData(QStringLiteral("test.batch%1").arg(i), SourceDesktopIdRole);
        item->setData(m_oldIconPath, SourceIconNameRole);
        item->setData(i == 1, SourceNoDisplayRole);
        items.append(item);
    }
    m_sourceModel.invisibleRootItem()->insertRows(0, items);
    QCOMPARE(spy.count(), 1);
    QCOMPARE(spy.first().at(1).toInt(), 0);
    QCOMPARE(spy.first().at(2).toInt(), 1);
    QCOMPARE(apps.rowCount(), 3);
    QCOMPARE(apps.index(0, 0).data(AppsModel::DesktopIdRole).toString(), QStringLiteral("test.batch0"));
    QCOMPARE(apps.index(1, 0).data(AppsModel::DesktopIdRole).toString(), QStringLiteral("test.batch2"));
    QVERIFY(m_sourceModel.removeRows(0, items.size()));
}

QTEST_MAIN(TestAppsModelIcon)
#include "appsmodelicontest.moc"
