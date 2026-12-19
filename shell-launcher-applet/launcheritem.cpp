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
#include <containment.h>
#include <pluginloader.h>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QGuiApplication>
#include <QWindow>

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

QObject *LauncherItem::folderApplicationBackend() const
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
    connect(&controller, &LauncherController::visibleChanged, this, &LauncherService::onVisibleChanged);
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
    LauncherController::instance().setVisible(false);
    delete m_host.data();
}

LauncherItem *LauncherService::source() const
{
    return m_source;
}

LauncherItem *LauncherService::preferredButton() const
{
    auto root = qobject_cast<DContainment *>(DPluginLoader::instance()->rootApplet());
    if (!root)
        return nullptr;
    LauncherItem *fallback = nullptr;
    for (auto item : root->applets()) {
        auto panel = qobject_cast<DContainment *>(item);
        if (!panel || panel->pluginId() != "org.deepin.ds.dock")
            continue;
        const auto screen = panel->property("dockScreen").value<QScreen *>();
        if (!screen || !qGuiApp->screens().contains(screen))
            continue;
        for (auto child : panel->applets()) {
            auto button = qobject_cast<LauncherItem *>(child);
            if (!button || !button->rootObject())
                continue;
            if (screen == m_lastScreen)
                return button;
            if (!fallback || screen == qGuiApp->primaryScreen())
                fallback = button;
        }
    }
    return fallback;
}

bool LauncherService::bind(LauncherItem *button)
{
    if (!button || !button->rootObject())
        return false;
    auto screen = button->parentApplet()->property("dockScreen").value<QScreen *>();
    if (!screen || !qGuiApp->screens().contains(screen))
        return false;
    auto &controller = LauncherController::instance();
    controller.cancelHide();
    if (!m_host) {
        auto engine = DQmlEngine().engine();
        const auto url = QUrl::fromLocalFile(button->pluginMetaData().pluginDir() + "/LauncherHost.qml");
        QQmlComponent component(engine, url, QQmlComponent::PreferSynchronous);
        m_host = component.createWithInitialProperties({{"sourceButton", QVariant::fromValue(button->rootObject())}});
        if (!m_host) {
            qCWarning(logApplet) << component.errors();
            return false;
        }
        m_host->setParent(this);
    } else {
        m_host->setProperty("sourceButton", QVariant::fromValue(button->rootObject()));
    }
    m_source = button;
    controller.setCurrentScreen(screen->name());
    Q_EMIT sourceChanged();
    return true;
}

void LauncherService::onVisibleChanged(bool visible)
{
    if (visible && !m_source && !bind(preferredButton())) {
        LauncherController::instance().setVisible(false);
        return;
    }
    if (!visible)
        m_source.clear();
    Q_EMIT sourceChanged();
}

void LauncherService::remember(LauncherItem *button)
{
    if (m_source == button)
        m_lastScreen = button->parentApplet()->property("dockScreen").value<QScreen *>();
}

void LauncherItem::shown(QWindow *frame)
{
    if (frame && frame->isVisible() && launcherActive()
        && frame->screen() == parentApplet()->property("dockScreen").value<QScreen *>())
        static_cast<LauncherService *>(service())->remember(this);
}

void LauncherService::release(LauncherItem *button)
{
    if (m_source == button) {
        LauncherController::instance().setVisible(false);
        m_source.clear();
    }
    if (m_host && m_host->property("sourceButton").value<QObject *>() == button->rootObject())
        m_host->setProperty("sourceButton", QVariant::fromValue<QObject *>(nullptr));
}

void LauncherService::toggle(LauncherItem *button)
{
    auto &controller = LauncherController::instance();
    if (controller.visible() && m_source == button) {
        controller.setVisible(false);
        return;
    }
    if (bind(button))
        controller.setVisible(true);
}

bool LauncherItem::init()
{
    auto shared = static_cast<LauncherService *>(service());
    connect(shared, &LauncherService::sourceChanged, this, &LauncherItem::launcherActiveChanged);
    connect(this, &DApplet::aboutToRemove, this, [this, shared] { shared->release(this); });
    return DApplet::init();
}

bool LauncherItem::launcherActive() const
{
    return static_cast<LauncherService *>(service())->source() == this && LauncherController::instance().visible();
}

void LauncherItem::toggle()
{
    static_cast<LauncherService *>(service())->toggle(this);
}

D_APPLET_SERVICE(LauncherService, LauncherItem)
}


#include "launcheritem.moc"
