// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
//
// SPDX-License-Identifier: GPL-3.0-or-later

#include "launcheritem.h"
#include "pluginfactory.h"
#include "../launchercontroller.h"
#include "../desktopintegration.h"
#include <appsmodel.h>
#include <usagepreferences.h>
#include <itemarrangementproxymodel.h>
#include <blurhashimageprovider.h>

#include <QLoggingCategory>
#include <QDBusConnection>

#include <applet.h>
#include <appletbridge.h>
#include <qmlengine.h>

DS_USE_NAMESPACE
namespace {
Q_LOGGING_CATEGORY(logApplet, "org.deepin.dde.launchpad.applet")
}

namespace dock {

LauncherItem::LauncherItem(QObject *parent)
    : DApplet(parent)
    , m_iconName("deepin-launcher")
{
    qCDebug(logApplet) << "Initializing LauncherItem applet";
}

QObject *LauncherService::folderApplicationBackend() const
{
    return &DesktopIntegration::instance();
}

bool LauncherService::load()
{
    DAppletBridge bridge(QStringLiteral("org.deepin.ds.dde-apps"));
    auto applet = bridge.applet();
    if (!applet) {
        qCWarning(logApplet) << "Unable to load launchpad without the dde-apps applet";
        return false;
    }

    auto model = applet->property("appModel").value<QAbstractItemModel *>();
    if (!model) {
        qCWarning(logApplet) << "dde-apps did not provide an application model";
        return false;
    }

    auto folders = applet->property("appGroupModel").value<QAbstractItemModel *>();
    if (!folders) return false;
    ItemArrangementProxyModel::instance().setFolderModel(folders);

    auto &appsModel = AppsModel::instance();
    appsModel.setSourceModel(model);
    UsagePreferences::instance().setSources(model, folders);
    appsModel.setReady(applet->property("appModelReady").toBool());
    appsModel.setDdeCategories(applet->property("ddeCategories").toMap());
    connect(applet, SIGNAL(appModelReadyChanged(bool)), &appsModel, SLOT(setReady(bool)));

    qCInfo(logApplet) << "Using dde-shell shared application model";
    return true;
}

bool LauncherService::init()
{
    auto engine = DQmlEngine().engine();
    if (!engine->imageProvider("blurhash"))
        engine->addImageProvider("blurhash", new BlurhashImageProvider);
    auto &controller = LauncherController::instance();
    // A D-Bus request can arrive while the dock has no launcher entries.
    connect(&controller, &LauncherController::Shown, this, [this] {
        if (m_activePanelId.isEmpty())
            LauncherController::instance().setVisible(false);
    }, Qt::QueuedConnection);
    auto connection = QDBusConnection::sessionBus();
    if (connection.isConnected()) {
        if (!connection.registerObject("/org/deepin/dde/Launcher1", &controller))
            return false;
        if (!connection.registerService("org.deepin.dde.Launcher1")) {
            connection.unregisterObject("/org/deepin/dde/Launcher1");
            return false;
        }
        m_registered = true;
    }
    return true;
}

void LauncherService::destroy()
{
    if (m_registered) {
        auto bus = QDBusConnection::sessionBus();
        bus.unregisterService("org.deepin.dde.Launcher1");
        bus.unregisterObject("/org/deepin/dde/Launcher1");
        m_registered = false;
    }
}

D_APPLET_SERVICE(LauncherService, LauncherItem)
}


#include "launcheritem.moc"
