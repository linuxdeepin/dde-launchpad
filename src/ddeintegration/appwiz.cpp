// SPDX-FileCopyrightText: 2023 - 2026 UnionTech Software Technology Co., Ltd.
//
// SPDX-License-Identifier: GPL-3.0-or-later

#include "appwiz.h"

#include "DaemonLauncher1.h"

#include <QThreadPool>
#include <DDesktopEntry>
#include <QLoggingCategory>

#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusObjectPath>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusReply>
#include <QFileInfo>
#include <QLocale>
#include <QProcess>
#include <QStandardPaths>

Q_DECLARE_LOGGING_CATEGORY(logDdeIntegration)

using DaemonLauncher1 = __DaemonLauncher1;

DCORE_USE_NAMESPACE

namespace {

// The D-Bus names of the PackageKit daemon, used as the fallback uninstallation
// backend on distributions which don't ship the dde daemon (e.g. Fedora).
const QString PackageKitService = QStringLiteral("org.freedesktop.PackageKit");
const QString PackageKitPath = QStringLiteral("/org/freedesktop/PackageKit");
const QString PackageKitInterface = QStringLiteral("org.freedesktop.PackageKit");
const QString PackageKitTransactionInterface = QStringLiteral("org.freedesktop.PackageKit.Transaction");

// Values of PkFilterEnum, PkInfoEnum and PkExitEnum from packagekit's pk-enum.h.
// Bitfield arguments carry one (1 << value) bit per enum member.
//
// PackageKit exposes these bitfields as D-Bus uint (u), so they must be stored
// as quint32. qulonglong would be marshalled as D-Bus uint64 (t), which the
// PackageKit D-Bus interface does not accept.
constexpr quint32 PkFilterInstalled = quint32(1) << 2;          // PK_FILTER_ENUM_INSTALLED
constexpr quint32 PkTransactionFlagNone = 0;                     // PK_TRANSACTION_FLAG_ENUM_NONE
constexpr uint PkInfoInstalled = 1;                              // PK_INFO_ENUM_INSTALLED
constexpr uint PkExitSuccess = 1;                                 // PK_EXIT_ENUM_SUCCESS

QStringList packageKitHints()
{
    return {
        QStringLiteral("locale=%1").arg(QLocale().name()),
        QStringLiteral("background=false"),
        QStringLiteral("interactive=true"),
    };
}

// Ask the rpm database which package owns the given desktop file, this is how
// the app is mapped to a package on rpm based distributions such as Fedora.
QString ownerPackageOfDesktopFile(const QString &desktopFileFullPath)
{
    const QString rpm = QStandardPaths::findExecutable(QStringLiteral("rpm"));
    if (rpm.isEmpty()) {
        qCWarning(logDdeIntegration) << "rpm is not available, cannot resolve the package owning" << desktopFileFullPath;
        return QString();
    }

    QProcess process;
    process.start(rpm, {QStringLiteral("-qf"), QStringLiteral("--qf"), QStringLiteral("%{NAME}\n"), desktopFileFullPath});
    if (!process.waitForStarted() || !process.waitForFinished(30000)) {
        process.kill();
        process.waitForFinished();
        qCWarning(logDdeIntegration) << "Failed to query rpm for the package owning" << desktopFileFullPath;
        return QString();
    }
    if (process.exitCode() != 0) {
        // The file is not owned by any package, e.g. a user-level .desktop file.
        qCDebug(logDdeIntegration) << desktopFileFullPath << "is not owned by any rpm package:" << process.readAllStandardError();
        return QString();
    }

    // In rare cases multiple packages own the same desktop file, just take the first one.
    return QString::fromLocal8Bit(process.readAllStandardOutput()).section(QLatin1Char('\n'), 0, 0).trimmed();
}

}

AppWiz::AppWiz(QObject *parent)
    : QObject(parent)
    , m_dbusDaemonLauncherIface(new DaemonLauncher1(DaemonLauncher1::staticInterfaceName(), "/org/deepin/dde/daemon/Launcher1",
                                                    QDBusConnection::sessionBus(), this))
{
    qCDebug(logDdeIntegration) << "Initializing AppWiz";
}

AppWiz::~AppWiz()
{
    qCDebug(logDdeIntegration) << "Destroying AppWiz";
}

void AppWiz::requestUninstall(const QString &desktopFileFullPath)
{
    if (isDaemonLauncherAvailable()) {
        legacyRequestUninstall(desktopFileFullPath);
        return;
    }

    // The dde daemon launcher only exists on deepin systems, on other distributions
    // such as Fedora we remove the package owning the desktop file via PackageKit.
    qCInfo(logDdeIntegration) << "The dde daemon launcher is not available, uninstalling" << desktopFileFullPath << "via PackageKit";
    uninstallViaPackageKit(desktopFileFullPath);
}

bool AppWiz::isDaemonLauncherAvailable() const
{
    QDBusConnectionInterface *bus = QDBusConnection::sessionBus().interface();
    if (!bus) {
        return false;
    }

    const QString service = DaemonLauncher1::staticInterfaceName();
    const QDBusReply<bool> registered = bus->isServiceRegistered(service);
    if (registered.isValid() && registered.value()) {
        return true;
    }

    const QDBusReply<QStringList> activatable = bus->activatableServiceNames();
    return activatable.isValid() && activatable.value().contains(service);
}

// TODO: remove this and the whole m_dbusDaemonLauncherIface thing once we have a modern "appwiz" service for uninstalling apps.
void AppWiz::legacyRequestUninstall(const QString &desktopFileFullPath)
{

    QThreadPool::globalInstance()->start([desktopFileFullPath, this](){

        DDesktopEntry desktopEntry(desktopFileFullPath);
        if (desktopEntry.status() != DDesktopEntry::NoError) {
            qCWarning(logDdeIntegration) << "Desktop file is invalid:" << desktopFileFullPath;
            return;
        }

        if (!desktopEntry.stringValue("X-Deepin-PreUninstall").isEmpty()) {
            QFileInfo desktopFileInfo(desktopFileFullPath);
            bool writable = desktopFileInfo.isWritable();
            if (writable) {
                qCDebug(logDdeIntegration) << "Desktop file" << desktopFileFullPath << "is writable, it might be a user-level .desktop file, avoiding execute the PreUninstall command.";
            } else {
                const QString & preUninstallScript = desktopEntry.stringValue("X-Deepin-PreUninstall");
                // The script is usually a shell script, we need to execute it and check the return code.
                // We don't need pkexec, execute it directly.
                // If error, we should print the stderr and return.
                QStringList args = QProcess::splitCommand(preUninstallScript);
                QProcess process;
                if (args.size() < 1) {
                    qCDebug(logDdeIntegration) << "Pre-uninstall script" << preUninstallScript << "is invalid, aborting uninstallation for" << desktopFileFullPath;
                    return;
                } else if (args.size() == 1) {
                    process.start(args[0]);
                } else {
                    process.start(args[0], args.mid(1));
                }
                bool succ = process.waitForFinished(-1);
                if (!succ || process.exitCode() != 0) {
                    const int exitCode = process.exitCode();
                    qCDebug(logDdeIntegration) << "Pre-uninstall script" << preUninstallScript << "exited with exit code:" << exitCode << process.error();
                    switch (exitCode) {
                    case 101:
                        qCDebug(logDdeIntegration) << "Which means user canceled uninstallation for" << desktopFileFullPath;
                        qCDebug(logDdeIntegration) << "Thus aborting the uninstallation.";
                        return;
                    case 103:
                        qCDebug(logDdeIntegration) << "Which means there is a running instance of the pre-uninstall script for" << desktopFileFullPath;
                        qCDebug(logDdeIntegration) << "Thus aborting the uninstallation.";
                        return;
                    default:
                        qCDebug(logDdeIntegration) << "stderr:" << process.readAllStandardError();
                        qCDebug(logDdeIntegration) << "stdout:" << process.readAllStandardOutput();
                        qCDebug(logDdeIntegration) << "Will continue uninstallation for" << desktopFileFullPath;
                    }
                }
                qCDebug(logDdeIntegration) << "Pre-uninstall script" << preUninstallScript << "succeeded.";
            }
        }
    
        QDBusPendingReply rpy = m_dbusDaemonLauncherIface->RequestUninstall(desktopFileFullPath, true);
        if (rpy.isError()) {
            qCDebug(logDdeIntegration) << rpy.error();
        }
    });
}

void AppWiz::uninstallViaPackageKit(const QString &desktopFileFullPath)
{
    if (m_packageKitActive) {
        qCWarning(logDdeIntegration) << "Another PackageKit uninstallation is already in progress, ignoring" << desktopFileFullPath;
        return;
    }

    if (desktopFileFullPath.isEmpty()) {
        qCWarning(logDdeIntegration) << "The desktop file path is empty, cannot uninstall it via PackageKit";
        return;
    }

    m_packageKitActive = true;

    // Querying the rpm database blocks, do it in a worker thread and continue in the main thread.
    QThreadPool::globalInstance()->start([this, desktopFileFullPath]() {
        const QString packageName = ownerPackageOfDesktopFile(desktopFileFullPath);
        QMetaObject::invokeMethod(this, [this, packageName]() {
            if (packageName.isEmpty()) {
                qCWarning(logDdeIntegration) << "Failed to resolve the package name, aborting the PackageKit uninstallation";
                resetPackageKitTransaction();
                return;
            }

            m_packageKitPackageName = packageName;
            startPackageKitResolve();
        });
    });
}

void AppWiz::startPackageKitResolve()
{
    qCInfo(logDdeIntegration) << "Resolving installed package" << m_packageKitPackageName << "via PackageKit";
    m_packageKitRemoving = false;
    createPackageKitTransaction([this]() {
        if (!connectPackageKitTransactionSignals()) {
            resetPackageKitTransaction();
            return;
        }

        callPackageKitTransactionMethod(QStringLiteral("SetHints"), {packageKitHints()});
        callPackageKitTransactionMethod(QStringLiteral("Resolve"),
                                        {QVariant::fromValue(PkFilterInstalled), QStringList{m_packageKitPackageName}});
    });
}

void AppWiz::startPackageKitRemove()
{
    qCInfo(logDdeIntegration) << "Removing packages via PackageKit:" << m_packageKitResolvedIds;

    // A PackageKit transaction is single use, disconnect the resolve transaction
    // before creating the remove one.
    disconnectPackageKitTransactionSignals();
    m_packageKitTransactionPath.clear();

    createPackageKitTransaction([this]() {
        m_packageKitRemoving = true;
        if (!connectPackageKitTransactionSignals()) {
            resetPackageKitTransaction();
            return;
        }

        callPackageKitTransactionMethod(QStringLiteral("SetHints"), {packageKitHints()});
        // Same semantics as `dnf remove` / `pkcon remove`: allow removing dependent
        // packages and clean up dependencies which are not required anymore.
        callPackageKitTransactionMethod(QStringLiteral("RemovePackages"),
                                        {QVariant::fromValue(PkTransactionFlagNone), m_packageKitResolvedIds, true, true});
    });
}

void AppWiz::createPackageKitTransaction(const std::function<void ()> &onCreated)
{
    QDBusMessage message = QDBusMessage::createMethodCall(PackageKitService, PackageKitPath, PackageKitInterface,
                                                          QStringLiteral("CreateTransaction"));
    QDBusPendingCall pendingCall = QDBusConnection::systemBus().asyncCall(message);
    auto *watcher = new QDBusPendingCallWatcher(pendingCall, this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, onCreated](QDBusPendingCallWatcher *self) {
        self->deleteLater();
        const QDBusPendingReply<QDBusObjectPath> reply = *self;
        if (reply.isError()) {
            qCWarning(logDdeIntegration) << "Failed to create a PackageKit transaction:" << reply.error().message();
            resetPackageKitTransaction();
            return;
        }

        m_packageKitTransactionPath = reply.value().path();
        qCDebug(logDdeIntegration) << "Created PackageKit transaction" << m_packageKitTransactionPath;
        onCreated();
    });
}

void AppWiz::callPackageKitTransactionMethod(const QString &method, const QVariantList &args)
{
    if (m_packageKitTransactionPath.isEmpty()) {
        qCWarning(logDdeIntegration) << "Cannot call the PackageKit transaction method" << method << "without a transaction";
        return;
    }

    QDBusMessage message = QDBusMessage::createMethodCall(PackageKitService, m_packageKitTransactionPath,
                                                          PackageKitTransactionInterface, method);
    message.setArguments(args);
    QDBusPendingCall pendingCall = QDBusConnection::systemBus().asyncCall(message);
    auto *watcher = new QDBusPendingCallWatcher(pendingCall, this);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [method](QDBusPendingCallWatcher *self) {
        self->deleteLater();
        const QDBusPendingReply<> reply = *self;
        if (reply.isError()) {
            qCWarning(logDdeIntegration) << "The PackageKit transaction method" << method << "failed:" << reply.error().message();
        }
    });
}

bool AppWiz::connectPackageKitTransactionSignals()
{
    QDBusConnection systemBus = QDBusConnection::systemBus();
    bool ok = systemBus.connect(PackageKitService, m_packageKitTransactionPath, PackageKitTransactionInterface,
                                QStringLiteral("Package"), this, SLOT(onPackageKitPackage(uint,QString,QString)));
    ok &= systemBus.connect(PackageKitService, m_packageKitTransactionPath, PackageKitTransactionInterface,
                            QStringLiteral("Finished"), this, SLOT(onPackageKitFinished(uint,uint)));
    ok &= systemBus.connect(PackageKitService, m_packageKitTransactionPath, PackageKitTransactionInterface,
                            QStringLiteral("ErrorCode"), this, SLOT(onPackageKitErrorCode(uint,QString)));
    ok &= systemBus.connect(PackageKitService, m_packageKitTransactionPath, PackageKitTransactionInterface,
                            QStringLiteral("Destroy"), this, SLOT(onPackageKitDestroy()));
    if (!ok) {
        qCWarning(logDdeIntegration) << "Failed to connect to the signals of the PackageKit transaction" << m_packageKitTransactionPath;
    }
    return ok;
}

void AppWiz::disconnectPackageKitTransactionSignals()
{
    if (m_packageKitTransactionPath.isEmpty()) {
        return;
    }

    QDBusConnection systemBus = QDBusConnection::systemBus();
    systemBus.disconnect(PackageKitService, m_packageKitTransactionPath, PackageKitTransactionInterface,
                         QStringLiteral("Package"), this, SLOT(onPackageKitPackage(uint,QString,QString)));
    systemBus.disconnect(PackageKitService, m_packageKitTransactionPath, PackageKitTransactionInterface,
                         QStringLiteral("Finished"), this, SLOT(onPackageKitFinished(uint,uint)));
    systemBus.disconnect(PackageKitService, m_packageKitTransactionPath, PackageKitTransactionInterface,
                         QStringLiteral("ErrorCode"), this, SLOT(onPackageKitErrorCode(uint,QString)));
    systemBus.disconnect(PackageKitService, m_packageKitTransactionPath, PackageKitTransactionInterface,
                         QStringLiteral("Destroy"), this, SLOT(onPackageKitDestroy()));
}

void AppWiz::resetPackageKitTransaction()
{
    disconnectPackageKitTransactionSignals();
    m_packageKitTransactionPath.clear();
    m_packageKitPackageName.clear();
    m_packageKitResolvedIds.clear();
    m_packageKitRemoving = false;
    m_packageKitActive = false;
}

void AppWiz::onPackageKitPackage(uint info, const QString &packageId, const QString &summary)
{
    Q_UNUSED(summary)
    if (m_packageKitRemoving || info != PkInfoInstalled) {
        return;
    }

    qCDebug(logDdeIntegration) << "PackageKit resolved the installed package:" << packageId;
    if (!m_packageKitResolvedIds.contains(packageId)) {
        m_packageKitResolvedIds.append(packageId);
    }
}

void AppWiz::onPackageKitFinished(uint exitStatus, uint runtime)
{
    Q_UNUSED(runtime)
    if (!m_packageKitRemoving) {
        if (exitStatus != PkExitSuccess) {
            qCWarning(logDdeIntegration) << "Failed to resolve the package" << m_packageKitPackageName << "via PackageKit, exit status:" << exitStatus;
            resetPackageKitTransaction();
            return;
        }

        if (m_packageKitResolvedIds.isEmpty()) {
            qCWarning(logDdeIntegration) << "The package" << m_packageKitPackageName << "is not installed, aborting the PackageKit uninstallation";
            resetPackageKitTransaction();
            return;
        }

        startPackageKitRemove();
        return;
    }

    if (exitStatus == PkExitSuccess) {
        qCInfo(logDdeIntegration) << "Successfully uninstalled the packages:" << m_packageKitResolvedIds;
    } else {
        qCWarning(logDdeIntegration) << "Failed to uninstall the packages" << m_packageKitResolvedIds << "via PackageKit, exit status:" << exitStatus;
    }
    resetPackageKitTransaction();
}

void AppWiz::onPackageKitErrorCode(uint code, const QString &details)
{
    // PackageKit emits Finished after ErrorCode, the transaction is cleaned up there.
    qCWarning(logDdeIntegration) << "PackageKit transaction error" << code << ":" << details;
}

void AppWiz::onPackageKitDestroy()
{
    resetPackageKitTransaction();
}
