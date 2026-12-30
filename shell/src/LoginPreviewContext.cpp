#include "LoginPreviewContext.h"

#include <QHostInfo>
#include <QTimer>

PreviewUserModel::PreviewUserModel(QObject *parent)
    : QAbstractListModel(parent)
{
    const QString envUser = qEnvironmentVariable("USER", QStringLiteral("qwarks"));
    QString display = envUser;
    if (!display.isEmpty()) {
        display[0] = display[0].toUpper();
    }

    m_users.push_back({ envUser, display, QString() });
    if (envUser != QStringLiteral("qwarks")) {
        m_users.push_back({ QStringLiteral("qwarks"), QStringLiteral("Qwarks Live"), QString() });
    } else {
        m_users.push_back({ QStringLiteral("guest"), QStringLiteral("Guest Session"), QString() });
    }
}

int PreviewUserModel::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : m_users.size();
}

QVariant PreviewUserModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() < 0 || index.row() >= m_users.size()) {
        return {};
    }
    const auto &u = m_users.at(index.row());
    switch (role) {
    case NameRole:
        return u.name;
    case RealNameRole:
        return u.realName;
    case IconRole:
        return u.icon;
    default:
        return {};
    }
}

QHash<int, QByteArray> PreviewUserModel::roleNames() const
{
    return {
        { NameRole, "name" },
        { RealNameRole, "realName" },
        { IconRole, "icon" },
    };
}

PreviewSessionModel::PreviewSessionModel(QObject *parent)
    : QAbstractListModel(parent)
{
    m_sessions = {
        { QStringLiteral("Qwarks Desktop"), QStringLiteral("qwarks-wayland.desktop") },
        { QStringLiteral("Wayfire"), QStringLiteral("wayfire.desktop") },
        { QStringLiteral("Qwarks (Safe Mode)"), QStringLiteral("qwarks-safe.desktop") },
    };
}

int PreviewSessionModel::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : m_sessions.size();
}

QVariant PreviewSessionModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() < 0 || index.row() >= m_sessions.size()) {
        return {};
    }
    const auto &s = m_sessions.at(index.row());
    switch (role) {
    case NameRole:
        return s.name;
    case FileRole:
        return s.file;
    default:
        return {};
    }
}

QHash<int, QByteArray> PreviewSessionModel::roleNames() const
{
    return {
        { NameRole, "name" },
        { FileRole, "file" },
    };
}

QString PreviewSessionModel::nameAt(int idx) const
{
    if (idx >= 0 && idx < m_sessions.size()) {
        return m_sessions.at(idx).name;
    }
    return QStringLiteral("Qwarks Desktop");
}

void PreviewKeyboardProxy::setCapsLock(bool on)
{
    if (m_capsLock == on) {
        return;
    }
    m_capsLock = on;
    emit capsLockChanged();
}

PreviewSddmProxy::PreviewSddmProxy(PreviewSessionModel *sessions, QObject *parent)
    : QObject(parent)
    , m_sessions(sessions)
{
    m_hostName = QHostInfo::localHostName();
    if (m_hostName.isEmpty()) {
        m_hostName = QStringLiteral("qwarks");
    }
}

void PreviewSddmProxy::login(const QString &user, const QString &password, int sessionIndex)
{
    const QString sessionName = m_sessions ? m_sessions->nameAt(sessionIndex) : QStringLiteral("Qwarks Desktop");
    QTimer::singleShot(320, this, [this, user, password, sessionName]() {
        if (password == QStringLiteral("qwarks") || password == QStringLiteral("1234")) {
            emit loginSucceeded();
            emit previewLoggedIn(user, sessionName);
        } else {
            emit loginFailed();
        }
    });
}

void PreviewSddmProxy::powerOff()
{
    emit actionNotice(QStringLiteral("Preview mode: Power Off simulated"));
}

void PreviewSddmProxy::reboot()
{
    emit actionNotice(QStringLiteral("Preview mode: Restart simulated"));
}

void PreviewSddmProxy::suspend()
{
    emit actionNotice(QStringLiteral("Preview mode: Sleep simulated"));
}

void PreviewSddmProxy::hibernate()
{
    emit actionNotice(QStringLiteral("Preview mode: Hibernate simulated"));
}
