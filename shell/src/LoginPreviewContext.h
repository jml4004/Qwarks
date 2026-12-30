#pragma once

#include <QAbstractListModel>
#include <QObject>
#include <QString>
#include <QVariantMap>
#include <QVector>

class PreviewUserModel : public QAbstractListModel
{
    Q_OBJECT
    Q_PROPERTY(int lastIndex READ lastIndex CONSTANT)
    Q_PROPERTY(int count READ rowCount CONSTANT)

public:
    enum Roles {
        NameRole = Qt::UserRole + 1,
        RealNameRole,
        IconRole
    };

    explicit PreviewUserModel(QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role = Qt::DisplayRole) const override;
    QHash<int, QByteArray> roleNames() const override;
    int lastIndex() const { return 0; }

private:
    struct UserEntry {
        QString name;
        QString realName;
        QString icon;
    };
    QVector<UserEntry> m_users;
};

class PreviewSessionModel : public QAbstractListModel
{
    Q_OBJECT
    Q_PROPERTY(int lastIndex READ lastIndex CONSTANT)
    Q_PROPERTY(int count READ rowCount CONSTANT)

public:
    enum Roles {
        NameRole = Qt::UserRole + 1,
        FileRole
    };

    explicit PreviewSessionModel(QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role = Qt::DisplayRole) const override;
    QHash<int, QByteArray> roleNames() const override;
    int lastIndex() const { return 0; }
    QString nameAt(int idx) const;

private:
    struct SessionEntry {
        QString name;
        QString file;
    };
    QVector<SessionEntry> m_sessions;
};

class PreviewKeyboardProxy : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool capsLock READ capsLock WRITE setCapsLock NOTIFY capsLockChanged)

public:
    explicit PreviewKeyboardProxy(QObject *parent = nullptr) : QObject(parent) {}

    bool capsLock() const { return m_capsLock; }
    void setCapsLock(bool on);
    Q_INVOKABLE void toggleCapsLock() { setCapsLock(!m_capsLock); }

signals:
    void capsLockChanged();

private:
    bool m_capsLock = false;
};

class PreviewSddmProxy : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString hostName READ hostName CONSTANT)
    Q_PROPERTY(bool canPowerOff READ canPowerOff CONSTANT)
    Q_PROPERTY(bool canReboot READ canReboot CONSTANT)
    Q_PROPERTY(bool canSuspend READ canSuspend CONSTANT)
    Q_PROPERTY(bool canHibernate READ canHibernate CONSTANT)

public:
    explicit PreviewSddmProxy(PreviewSessionModel *sessions, QObject *parent = nullptr);

    QString hostName() const { return m_hostName; }
    bool canPowerOff() const { return true; }
    bool canReboot() const { return true; }
    bool canSuspend() const { return true; }
    bool canHibernate() const { return false; }

    Q_INVOKABLE void login(const QString &user, const QString &password, int sessionIndex);
    Q_INVOKABLE void powerOff();
    Q_INVOKABLE void reboot();
    Q_INVOKABLE void suspend();
    Q_INVOKABLE void hibernate();

signals:
    void loginFailed();
    void loginSucceeded();
    void previewLoggedIn(const QString &user, const QString &sessionName);
    void actionNotice(const QString &message);

private:
    PreviewSessionModel *m_sessions = nullptr;
    QString m_hostName;
};
