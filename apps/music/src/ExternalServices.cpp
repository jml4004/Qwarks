#include "ExternalServices.h"

#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusInterface>
#include <QDBusReply>
#include <QDesktopServices>
#include <QStandardPaths>
#include <QUrl>
#include <QVariantMap>

ExternalServices::ExternalServices(QObject *parent)
    : QObject(parent)
{
    m_librespotPath = QStandardPaths::findExecutable(QStringLiteral("librespot"));
    if (m_librespotPath.isEmpty()) {
        m_librespotPath = QStandardPaths::findExecutable(QStringLiteral("spotifyd"));
    }

    m_mprisTimer.setInterval(2500);
    connect(&m_mprisTimer, &QTimer::timeout, this, &ExternalServices::refreshMpris);
    m_mprisTimer.start();
    refreshMpris();
}

ExternalServices::~ExternalServices()
{
    stopLibrespot();
}

bool ExternalServices::librespotRunning() const
{
    return m_librespotProc && m_librespotProc->state() != QProcess::NotRunning;
}

void ExternalServices::refreshMpris()
{
    QVariantList players;
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected()) {
        return;
    }

    const QDBusReply<QStringList> namesReply = bus.interface()->registeredServiceNames();
    if (!namesReply.isValid()) {
        return;
    }

    for (const QString &svc : namesReply.value()) {
        if (!svc.startsWith(QStringLiteral("org.mpris.MediaPlayer2.")) || svc.contains(QStringLiteral("qwarks"))) {
            continue;
        }

        QDBusInterface props(svc,
                             QStringLiteral("/org/mpris/MediaPlayer2"),
                             QStringLiteral("org.freedesktop.DBus.Properties"),
                             bus);
        if (!props.isValid()) continue;

        auto getProp = [&](const QString &iface, const QString &prop) -> QVariant {
            QDBusReply<QDBusVariant> r = props.call(QStringLiteral("Get"), iface, prop);
            return r.isValid() ? r.value().variant() : QVariant();
        };

        const QString identity = getProp(QStringLiteral("org.mpris.MediaPlayer2"), QStringLiteral("Identity")).toString();
        const QString status = getProp(QStringLiteral("org.mpris.MediaPlayer2.Player"), QStringLiteral("PlaybackStatus")).toString();
        const QVariant metaVar = getProp(QStringLiteral("org.mpris.MediaPlayer2.Player"), QStringLiteral("Metadata"));

        QString title = QStringLiteral("Nothing playing");
        QString artist;
        QString artUrl;
        if (metaVar.canConvert<QVariantMap>()) {
            const QVariantMap md = metaVar.toMap();
            const QString t = md.value(QStringLiteral("xesam:title")).toString();
            if (!t.isEmpty()) title = t;
            const QStringList artists = md.value(QStringLiteral("xesam:artist")).toStringList();
            if (!artists.isEmpty()) artist = artists.join(QStringLiteral(", "));
            artUrl = md.value(QStringLiteral("mpris:artUrl")).toString();
        }

        QVariantMap p;
        p[QStringLiteral("service")] = svc;
        p[QStringLiteral("identity")] = identity.isEmpty() ? svc.mid(23) : identity;
        p[QStringLiteral("status")] = status.isEmpty() ? QStringLiteral("Stopped") : status;
        p[QStringLiteral("title")] = title;
        p[QStringLiteral("artist")] = artist;
        p[QStringLiteral("artUrl")] = artUrl;
        players.append(p);
    }

    if (players != m_mprisPlayers) {
        m_mprisPlayers = players;
        emit mprisChanged();
    }
}

void ExternalServices::mprisAction(const QString &serviceName, const QString &method)
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected()) return;
    QDBusInterface player(serviceName,
                          QStringLiteral("/org/mpris/MediaPlayer2"),
                          QStringLiteral("org.mpris.MediaPlayer2.Player"),
                          bus);
    if (player.isValid()) {
        player.asyncCall(method);
        QTimer::singleShot(250, this, &ExternalServices::refreshMpris);
    }
}

void ExternalServices::startLibrespot(const QString &deviceName, int bitrate)
{
    if (m_librespotPath.isEmpty()) {
        emit statusToast(QStringLiteral("Install 'librespot' to enable Spotify Connect"), true);
        return;
    }
    if (librespotRunning()) {
        return;
    }

    const QString name = deviceName.trimmed().isEmpty() ? QStringLiteral("Qwarks Music") : deviceName.trimmed();
    m_librespotProc = new QProcess(this);
    connect(m_librespotProc, QOverload<int, QProcess::ExitStatus>::of(&QProcess::finished),
            this, [this](int, QProcess::ExitStatus) {
        m_librespotStatus = QStringLiteral("Stopped");
        if (m_librespotProc) {
            m_librespotProc->deleteLater();
            m_librespotProc = nullptr;
        }
        emit librespotChanged();
    });

    if (m_librespotPath.endsWith(QStringLiteral("spotifyd"))) {
        m_librespotProc->start(m_librespotPath, {
            QStringLiteral("--no-daemon"),
            QStringLiteral("--device-name"), name,
            QStringLiteral("--bitrate"), QString::number(bitrate)
        });
    } else {
        m_librespotProc->start(m_librespotPath, {
            QStringLiteral("--name"), name,
            QStringLiteral("--bitrate"), QString::number(bitrate),
            QStringLiteral("--device-type"), QStringLiteral("computer")
        });
    }

    m_librespotStatus = QStringLiteral("Listening as '%1' on Spotify Connect").arg(name);
    emit librespotChanged();
    emit statusToast(m_librespotStatus);
}

void ExternalServices::stopLibrespot()
{
    if (!m_librespotProc) return;
    if (m_librespotProc->state() != QProcess::NotRunning) {
        m_librespotProc->terminate();
        if (!m_librespotProc->waitForFinished(400)) {
            m_librespotProc->kill();
            m_librespotProc->waitForFinished(200);
        }
    }
    m_librespotProc->deleteLater();
    m_librespotProc = nullptr;
    m_librespotStatus = QStringLiteral("Stopped");
    emit librespotChanged();
}

void ExternalServices::openWebService(const QString &url)
{
    if (!QDesktopServices::openUrl(QUrl(url))) {
        QProcess::startDetached(QStringLiteral("xdg-open"), { url });
    }
    emit statusToast(QStringLiteral("Opened web player — playback will appear in Now Playing via MPRIS2"));
}
