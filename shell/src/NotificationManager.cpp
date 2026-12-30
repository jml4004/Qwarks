#include "NotificationManager.h"

#include <QDBusConnection>
#include <QDateTime>
#include <QDebug>
#include <QTimer>

NotificationManager::NotificationManager(QObject *parent)
    : QObject(parent)
{
}

void NotificationManager::registerDBusService()
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected()) {
        qInfo() << "[qwarks-shell] Session D-Bus unavailable; using local notifications only.";
        return;
    }

    const bool registeredObj = bus.registerObject(
        QStringLiteral("/org/freedesktop/Notifications"),
        this,
        QDBusConnection::ExportScriptableContents);

    const bool registeredSvc = bus.registerService(QStringLiteral("org.freedesktop.Notifications"));
    if (registeredObj && registeredSvc) {
        qInfo() << "[qwarks-shell] Registered org.freedesktop.Notifications on session D-Bus.";
    } else {
        qInfo() << "[qwarks-shell] Another notification daemon owns org.freedesktop.Notifications; running local mode.";
    }
}

void NotificationManager::setDoNotDisturb(bool enabled)
{
    if (m_doNotDisturb == enabled) {
        return;
    }
    m_doNotDisturb = enabled;
    emit doNotDisturbChanged();
}

QStringList NotificationManager::GetCapabilities() const
{
    return {
        QStringLiteral("body"),
        QStringLiteral("persistence"),
        QStringLiteral("icon-static"),
    };
}

uint NotificationManager::Notify(const QString &appName,
                                 uint replacesId,
                                 const QString &appIcon,
                                 const QString &summary,
                                 const QString &body,
                                 const QStringList &actions,
                                 const QVariantMap &hints,
                                 int expireTimeout)
{
    Q_UNUSED(actions);
    Q_UNUSED(hints);

    const uint id = (replacesId > 0) ? replacesId : m_nextId++;
    const QString resolvedApp = appName.trimmed().isEmpty() ? QStringLiteral("System") : appName.trimmed();
    const QString resolvedIcon = appIcon.trimmed().isEmpty() ? QStringLiteral("dialog-information") : appIcon.trimmed();

    QVariantMap entry;
    entry[QStringLiteral("id")] = id;
    entry[QStringLiteral("appName")] = resolvedApp;
    entry[QStringLiteral("iconName")] = resolvedIcon;
    entry[QStringLiteral("summary")] = summary;
    entry[QStringLiteral("body")] = body;
    entry[QStringLiteral("time")] = QDateTime::currentDateTime().toString(QStringLiteral("HH:mm"));

    upsertEntry(m_history, entry, 25);
    emit historyChanged();

    if (!m_doNotDisturb) {
        upsertEntry(m_popups, entry, 4);
        emit popupsChanged();

        const int timeoutMs = (expireTimeout > 0) ? qBound(2000, expireTimeout, 15000) : 5500;
        QTimer::singleShot(timeoutMs, this, [this, id]() {
            if (removeById(m_popups, id)) {
                emit popupsChanged();
                emit NotificationClosed(id, 1); // 1 = expired
            }
        });
    }

    return id;
}

void NotificationManager::CloseNotification(uint id)
{
    const bool removedPopup = removeById(m_popups, id);
    const bool removedHist = removeById(m_history, id);
    if (removedPopup) {
        emit popupsChanged();
    }
    if (removedHist) {
        emit historyChanged();
    }
    if (removedPopup || removedHist) {
        emit NotificationClosed(id, 3); // 3 = closed by CloseNotification call
    }
}

QString NotificationManager::GetServerInformation(QString &vendor,
                                                  QString &version,
                                                  QString &specVersion) const
{
    vendor = QStringLiteral("Qwarks");
    version = QStringLiteral("0.1.0");
    specVersion = QStringLiteral("1.2");
    return QStringLiteral("qwarks-shell");
}

void NotificationManager::dismissPopup(uint id)
{
    if (removeById(m_popups, id)) {
        emit popupsChanged();
        emit NotificationClosed(id, 2); // 2 = dismissed by user
    }
}

void NotificationManager::removeFromHistory(uint id)
{
    if (removeById(m_history, id)) {
        emit historyChanged();
    }
}

void NotificationManager::clearHistory()
{
    if (!m_history.isEmpty()) {
        m_history.clear();
        emit historyChanged();
    }
    if (!m_popups.isEmpty()) {
        m_popups.clear();
        emit popupsChanged();
    }
}

void NotificationManager::sendSampleNotification(const QString &appName,
                                                 const QString &summary,
                                                 const QString &body,
                                                 const QString &icon)
{
    Notify(appName, 0, icon, summary, body, {}, {}, 5500);
}

void NotificationManager::upsertEntry(QVariantList &list, const QVariantMap &entry, int maxItems)
{
    const uint id = entry.value(QStringLiteral("id")).toUInt();
    removeById(list, id);
    list.prepend(entry);
    while (list.size() > maxItems) {
        list.removeLast();
    }
}

bool NotificationManager::removeById(QVariantList &list, uint id)
{
    for (int i = 0; i < list.size(); ++i) {
        if (list.at(i).toMap().value(QStringLiteral("id")).toUInt() == id) {
            list.removeAt(i);
            return true;
        }
    }
    return false;
}
