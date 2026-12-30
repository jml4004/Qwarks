#pragma once

#include <QObject>
#include <QString>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>

class NotificationManager : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.freedesktop.Notifications")

    Q_PROPERTY(QVariantList popups READ popups NOTIFY popupsChanged)
    Q_PROPERTY(QVariantList history READ history NOTIFY historyChanged)
    Q_PROPERTY(int historyCount READ historyCount NOTIFY historyChanged)
    Q_PROPERTY(bool doNotDisturb READ doNotDisturb WRITE setDoNotDisturb NOTIFY doNotDisturbChanged)

public:
    explicit NotificationManager(QObject *parent = nullptr);

    void registerDBusService();

    QVariantList popups() const { return m_popups; }
    QVariantList history() const { return m_history; }
    int historyCount() const { return m_history.size(); }

    bool doNotDisturb() const { return m_doNotDisturb; }
    void setDoNotDisturb(bool enabled);

    // Standard org.freedesktop.Notifications D-Bus methods
    Q_SCRIPTABLE QStringList GetCapabilities() const;
    Q_SCRIPTABLE uint Notify(const QString &appName,
                             uint replacesId,
                             const QString &appIcon,
                             const QString &summary,
                             const QString &body,
                             const QStringList &actions,
                             const QVariantMap &hints,
                             int expireTimeout);
    Q_SCRIPTABLE void CloseNotification(uint id);
    Q_SCRIPTABLE QString GetServerInformation(QString &vendor,
                                              QString &version,
                                              QString &specVersion) const;

    // QML helpers
    Q_INVOKABLE void dismissPopup(uint id);
    Q_INVOKABLE void removeFromHistory(uint id);
    Q_INVOKABLE void clearHistory();
    Q_INVOKABLE void sendSampleNotification(const QString &appName,
                                            const QString &summary,
                                            const QString &body,
                                            const QString &icon = QString());

signals:
    Q_SCRIPTABLE void NotificationClosed(uint id, uint reason);
    Q_SCRIPTABLE void ActionInvoked(uint id, const QString &actionKey);

    void popupsChanged();
    void historyChanged();
    void doNotDisturbChanged();

private:
    void upsertEntry(QVariantList &list, const QVariantMap &entry, int maxItems);
    bool removeById(QVariantList &list, uint id);

    uint m_nextId = 1;
    bool m_doNotDisturb = false;
    QVariantList m_popups;
    QVariantList m_history;
};
