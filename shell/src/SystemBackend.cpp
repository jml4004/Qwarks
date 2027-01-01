#include "SystemBackend.h"

#include <QDateTime>
#include <QDebug>
#include <QDir>
#include <QFile>
#include <QHostInfo>
#include <QProcess>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QtMath>
#include <functional>

namespace {

void runAsyncCommand(QObject *context, const QString &program, const QStringList &args,
                     const std::function<void(int, const QString &)> &onDone)
{
    if (QStandardPaths::findExecutable(program).isEmpty()) {
        return;
    }
    auto *proc = new QProcess(context);
    QObject::connect(proc, QOverload<int, QProcess::ExitStatus>::of(&QProcess::finished),
                     context, [proc, onDone](int exitCode, QProcess::ExitStatus) {
        const QString out = QString::fromUtf8(proc->readAllStandardOutput()).trimmed();
        proc->deleteLater();
        if (onDone) {
            onDone(exitCode, out);
        }
    });
    proc->start(program, args);
}

} // namespace

SystemBackend::SystemBackend(bool previewMode, QObject *parent)
    : QObject(parent)
    , m_previewMode(previewMode)
{
    m_username = qEnvironmentVariable("USER", QStringLiteral("qwarks"));
    m_hostname = QHostInfo::localHostName();
    if (m_hostname.isEmpty()) {
        m_hostname = QStringLiteral("qwarks");
    }

    updateClock();
    pollSystemStatus();
    startAudioMonitor();

    m_clockTimer.setInterval(1000);
    connect(&m_clockTimer, &QTimer::timeout, this, &SystemBackend::updateClock);
    m_clockTimer.start();

    m_statusTimer.setInterval(5000);
    connect(&m_statusTimer, &QTimer::timeout, this, &SystemBackend::pollSystemStatus);
    m_statusTimer.start();

    m_audioEventDebounce.setSingleShot(true);
    m_audioEventDebounce.setInterval(40);
    connect(&m_audioEventDebounce, &QTimer::timeout, this, &SystemBackend::pollAudio);
}

SystemBackend::~SystemBackend()
{
    if (m_audioMonitor && m_audioMonitor->state() != QProcess::NotRunning) {
        m_audioMonitor->terminate();
        if (!m_audioMonitor->waitForFinished(300)) {
            m_audioMonitor->kill();
            m_audioMonitor->waitForFinished(200);
        }
    }
}

void SystemBackend::startAudioMonitor()
{
    if (QStandardPaths::findExecutable(QStringLiteral("pactl")).isEmpty()) {
        return;
    }

    m_audioMonitor = new QProcess(this);
    connect(m_audioMonitor, &QProcess::readyReadStandardOutput, this, [this]() {
        const QString chunk = QString::fromUtf8(m_audioMonitor->readAllStandardOutput());
        if (chunk.contains(QStringLiteral("on sink")) || chunk.contains(QStringLiteral("on source"))) {
            m_audioEventDebounce.start();
        }
    });
    m_audioMonitor->start(QStringLiteral("pactl"), { QStringLiteral("subscribe") });
}

void SystemBackend::updateClock()
{
    const QDateTime now = QDateTime::currentDateTime();
    const QString timeStr = now.toString(QStringLiteral("HH:mm"));
    const QString dateStr = now.toString(QStringLiteral("ddd, MMM d"));
    const QString fullStr = now.toString(QStringLiteral("dddd, MMMM d"));

    if (timeStr != m_timeString || dateStr != m_dateString) {
        m_timeString = timeStr;
        m_dateString = dateStr;
        m_fullDateString = fullStr;
        emit clockChanged();
    }
}

void SystemBackend::pollSystemStatus()
{
    pollAudio();
    pollBrightness();
    pollNetwork();
    pollBluetooth();
    pollBattery();
}

void SystemBackend::pollAudio()
{
    if (!QStandardPaths::findExecutable(QStringLiteral("wpctl")).isEmpty()) {
        runAsyncCommand(this, QStringLiteral("wpctl"),
                        { QStringLiteral("get-volume"), QStringLiteral("@DEFAULT_AUDIO_SINK@") },
                        [this](int code, const QString &out) {
            if (code != 0 || out.isEmpty()) {
                pollAudioViaPactl();
                return;
            }
            static const QRegularExpression re(QStringLiteral(R"(Volume:\s*([0-9.]+))"));
            const auto match = re.match(out);
            if (match.hasMatch()) {
                const int vol = qBound(0, qRound(match.captured(1).toDouble() * 100.0), 100);
                const bool muted = out.contains(QStringLiteral("[MUTED]"));
                applyPolledAudio(vol, muted);
            }
        });

        runAsyncCommand(this, QStringLiteral("wpctl"),
                        { QStringLiteral("get-volume"), QStringLiteral("@DEFAULT_AUDIO_SOURCE@") },
                        [this](int code, const QString &out) {
            if (code != 0 || out.isEmpty()) {
                return;
            }
            applyPolledMic(out.contains(QStringLiteral("[MUTED]")));
        });
    } else {
        pollAudioViaPactl();
    }
}

void SystemBackend::pollAudioViaPactl()
{
    if (QStandardPaths::findExecutable(QStringLiteral("pactl")).isEmpty()) {
        return;
    }

    runAsyncCommand(this, QStringLiteral("pactl"),
                    { QStringLiteral("get-sink-volume"), QStringLiteral("@DEFAULT_SINK@") },
                    [this](int code, const QString &out) {
        if (code != 0 || out.isEmpty()) {
            return;
        }
        static const QRegularExpression pctRe(QStringLiteral(R"((\d+)%)"));
        const auto match = pctRe.match(out);
        if (!match.hasMatch()) {
            return;
        }
        const int vol = qBound(0, match.captured(1).toInt(), 100);
        runAsyncCommand(this, QStringLiteral("pactl"),
                        { QStringLiteral("get-sink-mute"), QStringLiteral("@DEFAULT_SINK@") },
                        [this, vol](int muteCode, const QString &muteOut) {
            const bool muted = (muteCode == 0) ? muteOut.contains(QStringLiteral("yes"), Qt::CaseInsensitive) : m_muted;
            applyPolledAudio(vol, muted);
        });
    });

    runAsyncCommand(this, QStringLiteral("pactl"),
                    { QStringLiteral("get-source-mute"), QStringLiteral("@DEFAULT_SOURCE@") },
                    [this](int code, const QString &out) {
        if (code == 0 && !out.isEmpty()) {
            applyPolledMic(out.contains(QStringLiteral("yes"), Qt::CaseInsensitive));
        }
    });
}

void SystemBackend::applyPolledAudio(int vol, bool muted)
{
    if (!m_hasPolledAudio) {
        m_hasPolledAudio = true;
        m_lastPolledVolume = vol;
        m_lastPolledMuted = muted;
        if (vol != m_volume || muted != m_muted) {
            m_volume = vol;
            m_muted = muted;
            emit audioChanged();
        }
        return;
    }

    if (vol == m_lastPolledVolume && muted == m_lastPolledMuted) {
        return;
    }

    m_lastPolledVolume = vol;
    m_lastPolledMuted = muted;

    const bool selfTriggered = m_selfAudioTimer.isValid() && m_selfAudioTimer.elapsed() < 450;
    if (vol != m_volume || muted != m_muted) {
        m_volume = vol;
        m_muted = muted;
        emit audioChanged();
    }
    if (!selfTriggered) {
        emit externalAudioChanged();
    }
}

void SystemBackend::applyPolledMic(bool micMuted)
{
    if (!m_hasPolledMic) {
        m_hasPolledMic = true;
        m_lastPolledMicMuted = micMuted;
        if (micMuted != m_micMuted) {
            m_micMuted = micMuted;
            emit micChanged();
        }
        return;
    }

    if (micMuted == m_lastPolledMicMuted) {
        return;
    }

    m_lastPolledMicMuted = micMuted;

    const bool selfTriggered = m_selfMicTimer.isValid() && m_selfMicTimer.elapsed() < 450;
    if (micMuted != m_micMuted) {
        m_micMuted = micMuted;
        emit micChanged();
    }
    if (!selfTriggered) {
        emit externalMicChanged();
    }
}

void SystemBackend::pollBrightness()
{
    runAsyncCommand(this, QStringLiteral("brightnessctl"),
                    { QStringLiteral("-m"), QStringLiteral("info") },
                    [this](int code, const QString &out) {
        if (code != 0 || out.isEmpty()) {
            return;
        }
        // Format: device,class,current,percent%,max
        const QStringList parts = out.split(QLatin1Char(','));
        if (parts.size() >= 4) {
            QString pct = parts.at(3);
            pct.remove(QLatin1Char('%'));
            bool ok = false;
            const int val = pct.toInt(&ok);
            if (ok && val != m_brightness) {
                m_brightness = qBound(5, val, 100);
                emit brightnessChanged();
            }
        }
    });
}

void SystemBackend::pollNetwork()
{
    runAsyncCommand(this, QStringLiteral("nmcli"),
                    { QStringLiteral("-t"), QStringLiteral("-f"), QStringLiteral("ACTIVE,SSID"), QStringLiteral("dev"), QStringLiteral("wifi") },
                    [this](int code, const QString &out) {
        if (code != 0) {
            return;
        }
        QString activeSsid;
        for (const QString &line : out.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
            if (line.startsWith(QStringLiteral("yes:"))) {
                activeSsid = line.mid(4);
                break;
            }
        }
        const bool enabled = !out.isEmpty();
        const QString displaySsid = activeSsid.isEmpty()
            ? (enabled ? QStringLiteral("Not Connected") : QStringLiteral("Off"))
            : activeSsid;
        if (enabled != m_wifiEnabled || displaySsid != m_wifiSsid) {
            m_wifiEnabled = enabled;
            m_wifiSsid = displaySsid;
            emit networkChanged();
        }
    });
}

void SystemBackend::pollBluetooth()
{
    runAsyncCommand(this, QStringLiteral("bluetoothctl"), { QStringLiteral("show") },
                    [this](int code, const QString &out) {
        if (code != 0 || out.isEmpty()) {
            return;
        }
        const bool powered = out.contains(QStringLiteral("Powered: yes"));
        if (powered != m_bluetoothEnabled) {
            m_bluetoothEnabled = powered;
            emit bluetoothChanged();
        }
    });
}

void SystemBackend::pollBattery()
{
    QDir psDir(QStringLiteral("/sys/class/power_supply"));
    if (!psDir.exists()) {
        return;
    }

    const QStringList entries = psDir.entryList({ QStringLiteral("BAT*") }, QDir::Dirs | QDir::NoDotAndDotDot);
    if (entries.isEmpty()) {
        if (m_hasBattery) {
            m_hasBattery = false;
            emit batteryChanged();
        }
        return;
    }

    const QString batPath = psDir.absoluteFilePath(entries.first());
    QFile capFile(batPath + QStringLiteral("/capacity"));
    QFile statFile(batPath + QStringLiteral("/status"));

    int pct = m_batteryPercent;
    bool charging = m_batteryCharging;

    if (capFile.open(QIODevice::ReadOnly | QIODevice::Text)) {
        pct = qBound(0, QString::fromUtf8(capFile.readAll()).trimmed().toInt(), 100);
    }
    if (statFile.open(QIODevice::ReadOnly | QIODevice::Text)) {
        const QString st = QString::fromUtf8(statFile.readAll()).trimmed();
        charging = (st == QStringLiteral("Charging") || st == QStringLiteral("Full"));
    }

    if (!m_hasBattery || pct != m_batteryPercent || charging != m_batteryCharging) {
        m_hasBattery = true;
        m_batteryPercent = pct;
        m_batteryCharging = charging;
        emit batteryChanged();
    }
}

void SystemBackend::setDoNotDisturb(bool enabled)
{
    if (m_doNotDisturb == enabled) {
        return;
    }
    m_doNotDisturb = enabled;
    emit doNotDisturbChanged();
}

void SystemBackend::setVolume(int value)
{
    const int clamped = qBound(0, value, 100);
    if (m_volume != clamped) {
        m_volume = clamped;
        emit audioChanged();
    }
    if (m_previewMode) {
        return;
    }
    m_selfAudioTimer.restart();
    if (!QStandardPaths::findExecutable(QStringLiteral("wpctl")).isEmpty()) {
        QProcess::startDetached(QStringLiteral("wpctl"), {
            QStringLiteral("set-volume"),
            QStringLiteral("@DEFAULT_AUDIO_SINK@"),
            QString::number(clamped) + QStringLiteral("%")
        });
    }
}

void SystemBackend::adjustVolume(int delta)
{
    const int next = qBound(0, m_volume + delta, 100);
    bool unmutedNow = false;
    if (delta > 0 && m_muted) {
        m_muted = false;
        unmutedNow = true;
    }

    const bool changed = (next != m_volume) || unmutedNow;
    m_volume = next;
    if (changed) {
        emit audioChanged();
    }

    if (m_previewMode) {
        return;
    }

    m_selfAudioTimer.restart();
    if (!QStandardPaths::findExecutable(QStringLiteral("wpctl")).isEmpty()) {
        if (unmutedNow) {
            QProcess::startDetached(QStringLiteral("wpctl"), {
                QStringLiteral("set-mute"),
                QStringLiteral("@DEFAULT_AUDIO_SINK@"),
                QStringLiteral("0")
            });
        }
        QProcess::startDetached(QStringLiteral("wpctl"), {
            QStringLiteral("set-volume"),
            QStringLiteral("@DEFAULT_AUDIO_SINK@"),
            QString::number(next) + QStringLiteral("%")
        });
    }
}

void SystemBackend::toggleMute()
{
    m_muted = !m_muted;
    emit audioChanged();
    if (m_previewMode) {
        return;
    }
    m_selfAudioTimer.restart();
    if (!QStandardPaths::findExecutable(QStringLiteral("wpctl")).isEmpty()) {
        QProcess::startDetached(QStringLiteral("wpctl"), {
            QStringLiteral("set-mute"),
            QStringLiteral("@DEFAULT_AUDIO_SINK@"),
            QStringLiteral("toggle")
        });
    }
}

void SystemBackend::toggleMicMute()
{
    m_micMuted = !m_micMuted;
    emit micChanged();
    if (m_previewMode) {
        return;
    }
    m_selfMicTimer.restart();
    if (!QStandardPaths::findExecutable(QStringLiteral("wpctl")).isEmpty()) {
        QProcess::startDetached(QStringLiteral("wpctl"), {
            QStringLiteral("set-mute"),
            QStringLiteral("@DEFAULT_AUDIO_SOURCE@"),
            QStringLiteral("toggle")
        });
    }
}

void SystemBackend::setBrightness(int value)
{
    const int clamped = qBound(5, value, 100);
    if (m_brightness != clamped) {
        m_brightness = clamped;
        emit brightnessChanged();
    }
    if (m_previewMode) {
        return;
    }
    if (!QStandardPaths::findExecutable(QStringLiteral("brightnessctl")).isEmpty()) {
        QProcess::startDetached(QStringLiteral("brightnessctl"), {
            QStringLiteral("set"),
            QString::number(clamped) + QStringLiteral("%")
        });
    }
}

void SystemBackend::adjustBrightness(int delta)
{
    setBrightness(m_brightness + delta);
}

void SystemBackend::toggleWifi()
{
    m_wifiEnabled = !m_wifiEnabled;
    m_wifiSsid = m_wifiEnabled ? QStringLiteral("Connecting...") : QStringLiteral("Off");
    emit networkChanged();

    if (!QStandardPaths::findExecutable(QStringLiteral("nmcli")).isEmpty()) {
        QProcess::startDetached(QStringLiteral("nmcli"), {
            QStringLiteral("radio"),
            QStringLiteral("wifi"),
            m_wifiEnabled ? QStringLiteral("on") : QStringLiteral("off")
        });
    }
}

void SystemBackend::toggleBluetooth()
{
    m_bluetoothEnabled = !m_bluetoothEnabled;
    emit bluetoothChanged();

    if (!QStandardPaths::findExecutable(QStringLiteral("bluetoothctl")).isEmpty()) {
        QProcess::startDetached(QStringLiteral("bluetoothctl"), {
            QStringLiteral("power"),
            m_bluetoothEnabled ? QStringLiteral("on") : QStringLiteral("off")
        });
    }
}

void SystemBackend::powerAction(const QString &action)
{
    if (m_previewMode) {
        qInfo() << "[qwarks-shell preview] Power action triggered:" << action;
        emit statusToast(QStringLiteral("Preview mode: '%1' simulated").arg(action));
        return;
    }

    if (action == QStringLiteral("lock")) {
        QProcess::startDetached(QStringLiteral("swaylock"), { QStringLiteral("-f"), QStringLiteral("-c"), QStringLiteral("111827") });
    } else if (action == QStringLiteral("suspend")) {
        QProcess::startDetached(QStringLiteral("systemctl"), { QStringLiteral("suspend") });
    } else if (action == QStringLiteral("reboot")) {
        QProcess::startDetached(QStringLiteral("systemctl"), { QStringLiteral("reboot") });
    } else if (action == QStringLiteral("poweroff")) {
        QProcess::startDetached(QStringLiteral("systemctl"), { QStringLiteral("poweroff") });
    } else if (action == QStringLiteral("logout")) {
        // Exit Wayfire cleanly so SDDM restores the login screen immediately
        QProcess::startDetached(QStringLiteral("sh"), {
            QStringLiteral("-c"),
            QStringLiteral("pkill -TERM -x wayfire || loginctl terminate-session \"$XDG_SESSION_ID\"")
        });
    }
}
