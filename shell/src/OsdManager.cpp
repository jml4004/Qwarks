#include "OsdManager.h"
#include "SystemBackend.h"

#include <QDBusConnection>
#include <QDBusInterface>
#include <QDBusMessage>
#include <QDebug>
#include <QProcess>
#include <QStandardPaths>

namespace {

constexpr auto kServiceName = "org.qwarks.Shell";
constexpr auto kObjectPath = "/org/qwarks/Shell/OSD";
constexpr auto kInterfaceName = "org.qwarks.Shell.OSD";
constexpr int kDefaultTimeoutMs = 1800;

int runFallbackHardwareCommand(const QString &action, int step)
{
    const QString stepStr = QString::number(step) + QStringLiteral("%");
    if (action == QStringLiteral("volume-up")) {
        if (QStandardPaths::findExecutable(QStringLiteral("wpctl")).isEmpty()) {
            return 1;
        }
        QProcess::execute(QStringLiteral("wpctl"), { QStringLiteral("set-mute"), QStringLiteral("@DEFAULT_AUDIO_SINK@"), QStringLiteral("0") });
        return QProcess::execute(QStringLiteral("wpctl"), { QStringLiteral("set-volume"), QStringLiteral("-l"), QStringLiteral("1.0"), QStringLiteral("@DEFAULT_AUDIO_SINK@"), stepStr + QStringLiteral("+") });
    }
    if (action == QStringLiteral("volume-down")) {
        if (QStandardPaths::findExecutable(QStringLiteral("wpctl")).isEmpty()) {
            return 1;
        }
        return QProcess::execute(QStringLiteral("wpctl"), { QStringLiteral("set-volume"), QStringLiteral("@DEFAULT_AUDIO_SINK@"), stepStr + QStringLiteral("-") });
    }
    if (action == QStringLiteral("volume-mute") || action == QStringLiteral("mute")) {
        if (QStandardPaths::findExecutable(QStringLiteral("wpctl")).isEmpty()) {
            return 1;
        }
        return QProcess::execute(QStringLiteral("wpctl"), { QStringLiteral("set-mute"), QStringLiteral("@DEFAULT_AUDIO_SINK@"), QStringLiteral("toggle") });
    }
    if (action == QStringLiteral("mic-mute")) {
        if (QStandardPaths::findExecutable(QStringLiteral("wpctl")).isEmpty()) {
            return 1;
        }
        return QProcess::execute(QStringLiteral("wpctl"), { QStringLiteral("set-mute"), QStringLiteral("@DEFAULT_AUDIO_SOURCE@"), QStringLiteral("toggle") });
    }
    if (action == QStringLiteral("brightness-up")) {
        if (QStandardPaths::findExecutable(QStringLiteral("brightnessctl")).isEmpty()) {
            return 1;
        }
        return QProcess::execute(QStringLiteral("brightnessctl"), { QStringLiteral("set"), stepStr + QStringLiteral("+") });
    }
    if (action == QStringLiteral("brightness-down")) {
        if (QStandardPaths::findExecutable(QStringLiteral("brightnessctl")).isEmpty()) {
            return 1;
        }
        return QProcess::execute(QStringLiteral("brightnessctl"), { QStringLiteral("set"), QStringLiteral("-n"), QStringLiteral("5%"), stepStr + QStringLiteral("-") });
    }
    return 2;
}

} // namespace

OsdManager::OsdManager(SystemBackend *backend, QObject *parent)
    : QObject(parent)
    , m_backend(backend)
{
    m_hideTimer.setSingleShot(true);
    m_hideTimer.setInterval(kDefaultTimeoutMs);
    connect(&m_hideTimer, &QTimer::timeout, this, &OsdManager::Hide);

    if (m_backend) {
        connect(m_backend, &SystemBackend::externalAudioChanged,
                this, &OsdManager::showVolumeState);
        connect(m_backend, &SystemBackend::externalMicChanged,
                this, &OsdManager::showMicState);
    }
}

void OsdManager::registerDBusService()
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected()) {
        qInfo() << "[qwarks-shell] Session D-Bus unavailable; OSD running in local mode.";
        return;
    }

    const bool registeredObj = bus.registerObject(
        QString::fromLatin1(kObjectPath),
        this,
        QDBusConnection::ExportScriptableContents);

    const bool registeredSvc = bus.registerService(QString::fromLatin1(kServiceName));
    if (registeredObj && registeredSvc) {
        qInfo() << "[qwarks-shell] Registered org.qwarks.Shell OSD service on session D-Bus.";
    } else {
        qInfo() << "[qwarks-shell] Could not claim org.qwarks.Shell on session D-Bus; OSD running locally.";
    }
}

int OsdManager::dispatchCliAction(const QString &action, int step)
{
    const QString normalized = action.trimmed().toLower();
    const int clampedStep = qBound(1, step, 50);

    QString method;
    bool takesStep = false;
    if (normalized == QStringLiteral("volume-up")) {
        method = QStringLiteral("VolumeUp");
        takesStep = true;
    } else if (normalized == QStringLiteral("volume-down")) {
        method = QStringLiteral("VolumeDown");
        takesStep = true;
    } else if (normalized == QStringLiteral("volume-mute") || normalized == QStringLiteral("mute")) {
        method = QStringLiteral("ToggleMute");
    } else if (normalized == QStringLiteral("mic-mute")) {
        method = QStringLiteral("ToggleMicMute");
    } else if (normalized == QStringLiteral("brightness-up")) {
        method = QStringLiteral("BrightnessUp");
        takesStep = true;
    } else if (normalized == QStringLiteral("brightness-down")) {
        method = QStringLiteral("BrightnessDown");
        takesStep = true;
    } else {
        qWarning("Unknown --osd action '%s'. Valid actions: volume-up, volume-down, volume-mute, mic-mute, brightness-up, brightness-down",
                 qPrintable(action));
        return 2;
    }

    QDBusConnection bus = QDBusConnection::sessionBus();
    if (bus.isConnected()) {
        QDBusInterface iface(QString::fromLatin1(kServiceName),
                             QString::fromLatin1(kObjectPath),
                             QString::fromLatin1(kInterfaceName),
                             bus);
        if (iface.isValid()) {
            const QDBusMessage reply = takesStep
                ? iface.call(method, clampedStep)
                : iface.call(method);
            if (reply.type() != QDBusMessage::ErrorMessage) {
                return 0;
            }
        }
    }

    // Fallback: apply hardware change directly if qwarks-shell isn't running yet
    return runFallbackHardwareCommand(normalized, clampedStep);
}

void OsdManager::VolumeUp(int step)
{
    if (!m_backend) {
        return;
    }
    m_backend->adjustVolume(qBound(1, step, 50));
    showVolumeState();
}

void OsdManager::VolumeDown(int step)
{
    if (!m_backend) {
        return;
    }
    m_backend->adjustVolume(-qBound(1, step, 50));
    showVolumeState();
}

void OsdManager::ToggleMute()
{
    if (!m_backend) {
        return;
    }
    m_backend->toggleMute();
    showVolumeState();
}

void OsdManager::ToggleMicMute()
{
    if (!m_backend) {
        return;
    }
    m_backend->toggleMicMute();
    showMicState();
}

void OsdManager::BrightnessUp(int step)
{
    if (!m_backend) {
        return;
    }
    m_backend->adjustBrightness(qBound(1, step, 50));
    showBrightnessState();
}

void OsdManager::BrightnessDown(int step)
{
    if (!m_backend) {
        return;
    }
    m_backend->adjustBrightness(-qBound(1, step, 50));
    showBrightnessState();
}

void OsdManager::Show(const QString &kind,
                      const QString &title,
                      const QString &subtitle,
                      int value,
                      bool muted,
                      bool hasProgress)
{
    m_kind = kind;
    m_title = title;
    m_subtitle = subtitle;
    m_value = qBound(0, value, 100);
    m_muted = muted;
    m_hasProgress = hasProgress;
    m_visible = true;

    emit stateChanged();
    m_hideTimer.start(kDefaultTimeoutMs);
}

void OsdManager::Hide()
{
    if (!m_visible) {
        return;
    }
    m_hideTimer.stop();
    m_visible = false;
    emit stateChanged();
}

void OsdManager::showVolumeState()
{
    const int vol = m_backend->volume();
    const bool isMuted = m_backend->muted() || vol == 0;
    const QString sub = m_backend->muted()
        ? QStringLiteral("Muted")
        : (QString::number(vol) + QStringLiteral("%"));

    Show(QStringLiteral("volume"),
         QStringLiteral("Volume"),
         sub,
         vol,
         isMuted,
         true);
}

void OsdManager::showBrightnessState()
{
    const int br = m_backend->brightness();
    Show(QStringLiteral("brightness"),
         QStringLiteral("Brightness"),
         QString::number(br) + QStringLiteral("%"),
         br,
         false,
         true);
}

void OsdManager::showMicState()
{
    const bool muted = m_backend->micMuted();
    Show(QStringLiteral("mic"),
         QStringLiteral("Microphone"),
         muted ? QStringLiteral("Muted") : QStringLiteral("Active"),
         muted ? 0 : 100,
         muted,
         false);
}
