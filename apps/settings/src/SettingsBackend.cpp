#include "SettingsBackend.h"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QHostInfo>
#include <QNetworkInterface>
#include <QProcess>
#include <QRegularExpression>
#include <QScreen>
#include <QSettings>
#include <QStandardPaths>
#include <QStorageInfo>
#include <QSysInfo>
#include <QTextStream>
#include <QTimeZone>
#include <functional>

namespace {

void runCmdAsync(QObject *ctx, const QString &prog, const QStringList &args,
                 const std::function<void(int, const QString &)> &cb)
{
    if (QStandardPaths::findExecutable(prog).isEmpty()) {
        if (cb) cb(-1, QStringLiteral("Command not found: ") + prog);
        return;
    }
    auto *p = new QProcess(ctx);
    QObject::connect(p, QOverload<int, QProcess::ExitStatus>::of(&QProcess::finished),
                     ctx, [p, cb](int code, QProcess::ExitStatus) {
        QString out = QString::fromUtf8(p->readAllStandardOutput()).trimmed();
        const QString err = QString::fromUtf8(p->readAllStandardError()).trimmed();
        if (out.isEmpty() && !err.isEmpty()) out = err;
        p->deleteLater();
        if (cb) cb(code, out);
    });
    p->start(prog, args);
}

QString formatGiB(qint64 bytes)
{
    return QStringLiteral("%1 GB").arg(bytes / (1024.0 * 1024.0 * 1024.0), 0, 'f', 1);
}

} // namespace

SettingsBackend::SettingsBackend(QObject *parent)
    : QObject(parent)
{
    loadSettings();
    buildSystemInfo();
    buildShortcutsAndDefaults();

    m_clockTimer.setInterval(1000);
    connect(&m_clockTimer, &QTimer::timeout, this, &SettingsBackend::updateClockTick);
    m_clockTimer.start();
    updateClockTick();

    refreshAll();
}

void SettingsBackend::setDarkMode(bool dark)
{
    if (m_darkMode == dark) return;
    m_darkMode = dark;
    saveSettings();
    emit appearanceChanged();
}

void SettingsBackend::setAccentColor(const QString &hex)
{
    if (m_accentColor == hex) return;
    m_accentColor = hex;
    saveSettings();
    emit appearanceChanged();
}

void SettingsBackend::setWindowOpacity(int pct)
{
    pct = qBound(60, pct, 100);
    if (m_windowOpacity == pct) return;
    m_windowOpacity = pct;
    saveSettings();
    emit appearanceChanged();
}

void SettingsBackend::setBlurRadius(int radius)
{
    radius = qBound(0, radius, 12);
    if (m_blurRadius == radius) return;
    m_blurRadius = radius;
    saveSettings();
    emit appearanceChanged();
}

void SettingsBackend::setWallpaperPath(const QString &path)
{
    if (m_wallpaperPath == path) return;
    m_wallpaperPath = path;
    saveSettings();
    emit appearanceChanged();
}

void SettingsBackend::setDpmsMinutes(int mins)
{
    mins = qBound(1, mins, 120);
    if (m_dpmsMinutes == mins) return;
    m_dpmsMinutes = mins;
    saveSettings();
    emit powerChanged();
}

void SettingsBackend::setLockMinutes(int mins)
{
    mins = qBound(1, mins, 120);
    if (m_lockMinutes == mins) return;
    m_lockMinutes = mins;
    saveSettings();
    emit powerChanged();
}

void SettingsBackend::setBrightness(int pct)
{
    pct = qBound(5, pct, 100);
    if (m_brightness == pct) return;
    m_brightness = pct;
    emit displaysChanged();
    if (!m_hasBacklight) {
        emit statusToast(QStringLiteral("No hardware backlight detected on this display (VM or external monitor)"), true);
        return;
    }
    runCmdAsync(this, QStringLiteral("brightnessctl"), { QStringLiteral("set"), QString::number(pct) + QStringLiteral("%") },
                [this](int code, const QString &out) {
        if (code != 0) {
            emit statusToast(out.isEmpty() ? QStringLiteral("Could not adjust brightness") : out, true);
        }
    });
}

void SettingsBackend::setVolume(int pct)
{
    pct = qBound(0, pct, 100);
    if (m_volume == pct) return;
    m_volume = pct;
    emit audioChanged();
    if (!QStandardPaths::findExecutable(QStringLiteral("wpctl")).isEmpty()) {
        QProcess::startDetached(QStringLiteral("wpctl"), { QStringLiteral("set-volume"), QStringLiteral("@DEFAULT_AUDIO_SINK@"), QString::number(pct) + QStringLiteral("%") });
    }
}

void SettingsBackend::setMuted(bool m)
{
    if (m_muted == m) return;
    m_muted = m;
    emit audioChanged();
    if (!QStandardPaths::findExecutable(QStringLiteral("wpctl")).isEmpty()) {
        QProcess::startDetached(QStringLiteral("wpctl"), { QStringLiteral("set-mute"), QStringLiteral("@DEFAULT_AUDIO_SINK@"), m ? QStringLiteral("1") : QStringLiteral("0") });
    }
}

void SettingsBackend::setMicMuted(bool m)
{
    if (m_micMuted == m) return;
    m_micMuted = m;
    emit audioChanged();
    if (!QStandardPaths::findExecutable(QStringLiteral("wpctl")).isEmpty()) {
        QProcess::startDetached(QStringLiteral("wpctl"), { QStringLiteral("set-mute"), QStringLiteral("@DEFAULT_AUDIO_SOURCE@"), m ? QStringLiteral("1") : QStringLiteral("0") });
    }
}

void SettingsBackend::refreshAll()
{
    loadDisplays();
    loadBattery();
    loadAudio();
    loadBrightness();
    loadNetworkInterfaces();
    loadDateTime();
    scanWifi();
    refreshBluetooth();
}

void SettingsBackend::refreshDateTime()
{
    loadDateTime();
}

void SettingsBackend::updateClockTick()
{
    const QDateTime now = QDateTime::currentDateTime();
    m_currentTimeText = now.toString(QStringLiteral("HH:mm:ss"));
    m_currentDateText = now.toString(QStringLiteral("dddd, MMMM d, yyyy"));
    m_currentDateIso = now.toString(QStringLiteral("yyyy-MM-dd"));
    m_currentTimeIso = now.toString(QStringLiteral("HH:mm:ss"));
    emit dateTimeTicked();
}

void SettingsBackend::loadDateTime()
{
    m_timeZone = QString::fromUtf8(QTimeZone::systemTimeZoneId());
    if (m_availableTimeZones.isEmpty()) {
        m_availableTimeZones = {
            QStringLiteral("UTC"),
            QStringLiteral("America/New_York"),
            QStringLiteral("America/Chicago"),
            QStringLiteral("America/Denver"),
            QStringLiteral("America/Los_Angeles"),
            QStringLiteral("America/Toronto"),
            QStringLiteral("America/Vancouver"),
            QStringLiteral("America/Mexico_City"),
            QStringLiteral("America/Sao_Paulo"),
            QStringLiteral("Europe/London"),
            QStringLiteral("Europe/Paris"),
            QStringLiteral("Europe/Berlin"),
            QStringLiteral("Europe/Madrid"),
            QStringLiteral("Europe/Rome"),
            QStringLiteral("Europe/Amsterdam"),
            QStringLiteral("Africa/Casablanca"),
            QStringLiteral("Africa/Cairo"),
            QStringLiteral("Africa/Johannesburg"),
            QStringLiteral("Asia/Dubai"),
            QStringLiteral("Asia/Kolkata"),
            QStringLiteral("Asia/Singapore"),
            QStringLiteral("Asia/Shanghai"),
            QStringLiteral("Asia/Tokyo"),
            QStringLiteral("Asia/Seoul"),
            QStringLiteral("Australia/Sydney"),
            QStringLiteral("Pacific/Auckland")
        };
    }

    runCmdAsync(this, QStringLiteral("timedatectl"), { QStringLiteral("show") },
                [this](int code, const QString &out) {
        if (code == 0) {
            for (const QString &line : out.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
                const int eq = line.indexOf(QLatin1Char('='));
                if (eq <= 0) continue;
                const QString k = line.left(eq).trimmed();
                const QString v = line.mid(eq + 1).trimmed();
                if (k == QStringLiteral("Timezone") && !v.isEmpty()) m_timeZone = v;
                else if (k == QStringLiteral("NTP")) m_ntpEnabled = (v == QStringLiteral("yes"));
                else if (k == QStringLiteral("NTPSynchronized")) m_ntpSynced = (v == QStringLiteral("yes"));
            }
            emit dateTimeChanged();
        }
    });

    runCmdAsync(this, QStringLiteral("timedatectl"), { QStringLiteral("list-timezones") },
                [this](int code, const QString &out) {
        if (code == 0) {
            const QStringList list = out.split(QLatin1Char('\n'), Qt::SkipEmptyParts);
            if (!list.isEmpty()) {
                m_availableTimeZones = list;
                emit dateTimeChanged();
            }
        }
    });
}

void SettingsBackend::setNtpEnabled(bool enabled)
{
    m_ntpEnabled = enabled;
    emit dateTimeChanged();
    runCmdAsync(this, QStringLiteral("timedatectl"),
                { QStringLiteral("set-ntp"), enabled ? QStringLiteral("true") : QStringLiteral("false") },
                [this, enabled](int code, const QString &out) {
        if (code == 0) {
            emit statusToast(enabled ? QStringLiteral("Automatic Network Time enabled") : QStringLiteral("Manual date & time enabled"));
            loadDateTime();
        } else {
            emit statusToast(out.isEmpty() ? QStringLiteral("Could not change Network Time setting") : out, true);
            loadDateTime();
        }
    });
}

void SettingsBackend::setTimeZone(const QString &tz)
{
    const QString clean = tz.trimmed();
    if (clean.isEmpty()) return;
    runCmdAsync(this, QStringLiteral("timedatectl"), { QStringLiteral("set-timezone"), clean },
                [this, clean](int code, const QString &out) {
        if (code == 0) {
            m_timeZone = clean;
            emit dateTimeChanged();
            updateClockTick();
            emit statusToast(QStringLiteral("Time zone set to %1").arg(clean));
        } else {
            emit statusToast(out.isEmpty() ? QStringLiteral("Could not set time zone") : out, true);
        }
    });
}

void SettingsBackend::setManualDateTime(const QString &dateIso, const QString &timeIso)
{
    const QString d = dateIso.trimmed();
    QString t = timeIso.trimmed();
    if (t.count(QLatin1Char(':')) == 1) {
        t += QStringLiteral(":00");
    }
    const QDate parsedDate = QDate::fromString(d, QStringLiteral("yyyy-MM-dd"));
    const QTime parsedTime = QTime::fromString(t, QStringLiteral("HH:mm:ss"));
    if (!parsedDate.isValid() || !parsedTime.isValid()) {
        emit statusToast(QStringLiteral("Use format YYYY-MM-DD and HH:MM:SS"), true);
        return;
    }

    const QString full = parsedDate.toString(QStringLiteral("yyyy-MM-dd")) + QLatin1Char(' ') + parsedTime.toString(QStringLiteral("HH:mm:ss"));
    auto applyTime = [this, full]() {
        runCmdAsync(this, QStringLiteral("timedatectl"), { QStringLiteral("set-time"), full },
                    [this, full](int code, const QString &out) {
            if (code == 0) {
                updateClockTick();
                loadDateTime();
                emit statusToast(QStringLiteral("Date & time updated to %1").arg(full));
            } else {
                emit statusToast(out.isEmpty() ? QStringLiteral("Could not set date & time") : out, true);
            }
        });
    };

    if (m_ntpEnabled) {
        runCmdAsync(this, QStringLiteral("timedatectl"), { QStringLiteral("set-ntp"), QStringLiteral("false") },
                    [this, applyTime](int, const QString &) {
            m_ntpEnabled = false;
            emit dateTimeChanged();
            applyTime();
        });
    } else {
        applyTime();
    }
}

void SettingsBackend::scanWifi()
{
    runCmdAsync(this, QStringLiteral("nmcli"), { QStringLiteral("radio"), QStringLiteral("wifi") },
                [this](int code, const QString &out) {
        if (code == 0) {
            m_wifiEnabled = (out.compare(QStringLiteral("enabled"), Qt::CaseInsensitive) == 0);
            emit networkChanged();
        }
    });

    runCmdAsync(this, QStringLiteral("nmcli"),
                { QStringLiteral("-t"), QStringLiteral("-f"), QStringLiteral("ACTIVE,SSID,SIGNAL,SECURITY,FREQ"), QStringLiteral("dev"), QStringLiteral("wifi"), QStringLiteral("list"), QStringLiteral("--rescan"), QStringLiteral("auto") },
                [this](int code, const QString &out) {
        if (code != 0) return;
        m_wifiNetworks.clear();
        m_activeWifi = m_wifiEnabled ? QStringLiteral("Not connected") : QStringLiteral("Wi-Fi Off");
        QStringList seen;
        for (const QString &line : out.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
            // Unescape nmcli's '\:' safely by replacing with placeholder before splitting
            QString safe = line;
            safe.replace(QStringLiteral("\\:"), QStringLiteral("\x1F"));
            const QStringList parts = safe.split(QLatin1Char(':'));
            if (parts.size() < 4) continue;
            QString ssid = parts.at(1);
            ssid.replace(QStringLiteral("\x1F"), QStringLiteral(":"));
            ssid = ssid.trimmed();
            if (ssid.isEmpty() || seen.contains(ssid)) continue;
            seen.append(ssid);

            const bool active = (parts.at(0) == QStringLiteral("yes"));
            if (active) m_activeWifi = ssid;

            QString band;
            if (parts.size() >= 5) {
                const int mhz = parts.at(4).split(QLatin1Char(' ')).first().toInt();
                if (mhz >= 5900) band = QStringLiteral("6 GHz");
                else if (mhz >= 4900) band = QStringLiteral("5 GHz");
                else if (mhz >= 2400) band = QStringLiteral("2.4 GHz");
            }

            QVariantMap net;
            net[QStringLiteral("ssid")] = ssid;
            net[QStringLiteral("active")] = active;
            net[QStringLiteral("signal")] = parts.at(2).toInt();
            net[QStringLiteral("security")] = parts.at(3).isEmpty() ? QStringLiteral("Open") : parts.at(3);
            net[QStringLiteral("band")] = band;
            m_wifiNetworks.append(net);
        }
        emit networkChanged();
    });
}

void SettingsBackend::toggleWifi()
{
    m_wifiEnabled = !m_wifiEnabled;
    emit networkChanged();
    if (!QStandardPaths::findExecutable(QStringLiteral("nmcli")).isEmpty()) {
        QProcess::startDetached(QStringLiteral("nmcli"), { QStringLiteral("radio"), QStringLiteral("wifi"), m_wifiEnabled ? QStringLiteral("on") : QStringLiteral("off") });
        emit statusToast(m_wifiEnabled ? QStringLiteral("Wi-Fi enabled") : QStringLiteral("Wi-Fi disabled"));
    }
}

void SettingsBackend::connectWifi(const QString &ssid, const QString &password)
{
    if (ssid.trimmed().isEmpty()) return;
    emit statusToast(QStringLiteral("Connecting to %1...").arg(ssid));

    auto doConnect = [this, ssid, password]() {
        QStringList args = { QStringLiteral("dev"), QStringLiteral("wifi"), QStringLiteral("connect"), ssid };
        if (!password.isEmpty()) {
            args << QStringLiteral("password") << password;
        }
        runCmdAsync(this, QStringLiteral("nmcli"), args, [this, ssid](int code, const QString &out) {
            if (code == 0) {
                emit statusToast(QStringLiteral("Connected to %1").arg(ssid));
                loadNetworkInterfaces();
                scanWifi();
            } else {
                emit statusToast(out.isEmpty() ? QStringLiteral("Could not connect to %1").arg(ssid) : out, true);
            }
        });
    };

    // If a new password was provided, clear any stale/broken saved profile for this SSID first
    // (common cause of 5 GHz WPA2/WPA3 negotiation failures in NetworkManager).
    if (!password.isEmpty()) {
        runCmdAsync(this, QStringLiteral("nmcli"), { QStringLiteral("connection"), QStringLiteral("delete"), QStringLiteral("id"), ssid },
                    [doConnect](int, const QString &) { doConnect(); });
    } else {
        doConnect();
    }
}

void SettingsBackend::disconnectWifi(const QString &ssid)
{
    if (ssid.trimmed().isEmpty()) return;
    emit statusToast(QStringLiteral("Disconnecting from %1...").arg(ssid));
    runCmdAsync(this, QStringLiteral("nmcli"), { QStringLiteral("connection"), QStringLiteral("down"), ssid },
                [this, ssid](int code, const QString &out) {
        if (code == 0) {
            emit statusToast(QStringLiteral("Disconnected from %1").arg(ssid));
            loadNetworkInterfaces();
            scanWifi();
        } else {
            emit statusToast(out.isEmpty() ? QStringLiteral("Could not disconnect") : out, true);
        }
    });
}

void SettingsBackend::connectBluetooth(const QString &mac)
{
    if (mac.trimmed().isEmpty()) return;
    emit statusToast(QStringLiteral("Connecting to %1...").arg(mac));
    runCmdAsync(this, QStringLiteral("bluetoothctl"), { QStringLiteral("connect"), mac },
                [this, mac](int code, const QString &out) {
        if (code == 0) {
            emit statusToast(QStringLiteral("Connected to %1").arg(mac));
            refreshBluetooth();
        } else {
            emit statusToast(out.isEmpty() ? QStringLiteral("Bluetooth connection failed") : out, true);
        }
    });
}

void SettingsBackend::toggleBluetooth()
{
    m_bluetoothEnabled = !m_bluetoothEnabled;
    emit bluetoothChanged();
    if (!QStandardPaths::findExecutable(QStringLiteral("bluetoothctl")).isEmpty()) {
        QProcess::startDetached(QStringLiteral("bluetoothctl"), { QStringLiteral("power"), m_bluetoothEnabled ? QStringLiteral("on") : QStringLiteral("off") });
        emit statusToast(m_bluetoothEnabled ? QStringLiteral("Bluetooth powered on") : QStringLiteral("Bluetooth powered off"));
    }
}

void SettingsBackend::refreshBluetooth()
{
    runCmdAsync(this, QStringLiteral("bluetoothctl"), { QStringLiteral("show") }, [this](int code, const QString &out) {
        if (code == 0) {
            m_bluetoothEnabled = out.contains(QStringLiteral("Powered: yes"));
            emit bluetoothChanged();
        }
    });
    runCmdAsync(this, QStringLiteral("bluetoothctl"), { QStringLiteral("devices") }, [this](int code, const QString &out) {
        if (code != 0) return;
        m_bluetoothDevices.clear();
        for (const QString &line : out.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
            if (!line.startsWith(QStringLiteral("Device "))) continue;
            const QString rest = line.mid(7);
            const int sp = rest.indexOf(QLatin1Char(' '));
            if (sp <= 0) continue;
            QVariantMap dev;
            dev[QStringLiteral("mac")] = rest.left(sp);
            dev[QStringLiteral("name")] = rest.mid(sp + 1);
            m_bluetoothDevices.append(dev);
        }
        emit bluetoothChanged();
    });
}

void SettingsBackend::applyWayfireSettings()
{
    saveSettings();
    const QString cfgDir = QDir::homePath() + QStringLiteral("/.config/qwarks");
    QDir().mkpath(cfgDir);
    const QString wfPath = cfgDir + QStringLiteral("/wayfire.ini");

    QString content;
    QFile inFile(wfPath);
    if (inFile.open(QIODevice::ReadOnly | QIODevice::Text)) {
        content = QString::fromUtf8(inFile.readAll());
        inFile.close();
    }

    if (!content.isEmpty()) {
        const QString alphaVal = QString::number(m_windowOpacity / 100.0, 'f', 2);
        content.replace(QRegularExpression(QStringLiteral(R"(set alpha [0-9.]+)")),
                        QStringLiteral("set alpha ") + alphaVal);
        content.replace(QRegularExpression(QStringLiteral(R"(kawase_radius\s*=\s*[0-9.]+)")),
                        QStringLiteral("kawase_radius = %1.0").arg(m_blurRadius));
        content.replace(QRegularExpression(QStringLiteral(R"(dpms_timeout\s*=\s*[0-9]+)")),
                        QStringLiteral("dpms_timeout = %1").arg(m_dpmsMinutes * 60));
        content.replace(QRegularExpression(QStringLiteral(R"(screensaver_timeout\s*=\s*[0-9]+)")),
                        QStringLiteral("screensaver_timeout = %1").arg(m_lockMinutes * 60));

        QFile outFile(wfPath);
        if (outFile.open(QIODevice::WriteOnly | QIODevice::Text | QIODevice::Truncate)) {
            outFile.write(content.toUtf8());
        }
    }
    emit statusToast(QStringLiteral("Saved Qwarks appearance & Wayfire settings"));
}

void SettingsBackend::launchApp(const QString &cmd)
{
    const QStringList parts = QProcess::splitCommand(cmd);
    if (!parts.isEmpty()) {
        QProcess::startDetached(parts.first(), parts.mid(1));
    }
}

void SettingsBackend::loadSettings()
{
    QSettings cfg(QStringLiteral("Qwarks"), QStringLiteral("qwarks-desktop"));
    m_darkMode = cfg.value(QStringLiteral("appearance/darkMode"), true).toBool();
    m_accentColor = cfg.value(QStringLiteral("appearance/accentColor"), QStringLiteral("#2697FF")).toString();
    m_windowOpacity = cfg.value(QStringLiteral("appearance/windowOpacity"), 95).toInt();
    m_blurRadius = cfg.value(QStringLiteral("appearance/blurRadius"), 5).toInt();
    m_wallpaperPath = cfg.value(QStringLiteral("appearance/wallpaper"), QStringLiteral("/usr/share/backgrounds/qwarks/wallpaper.png")).toString();
    m_dpmsMinutes = cfg.value(QStringLiteral("power/dpmsMinutes"), 10).toInt();
    m_lockMinutes = cfg.value(QStringLiteral("power/lockMinutes"), 15).toInt();
}

void SettingsBackend::saveSettings()
{
    QSettings cfg(QStringLiteral("Qwarks"), QStringLiteral("qwarks-desktop"));
    cfg.setValue(QStringLiteral("appearance/darkMode"), m_darkMode);
    cfg.setValue(QStringLiteral("appearance/accentColor"), m_accentColor);
    cfg.setValue(QStringLiteral("appearance/windowOpacity"), m_windowOpacity);
    cfg.setValue(QStringLiteral("appearance/blurRadius"), m_blurRadius);
    cfg.setValue(QStringLiteral("appearance/wallpaper"), m_wallpaperPath);
    cfg.setValue(QStringLiteral("power/dpmsMinutes"), m_dpmsMinutes);
    cfg.setValue(QStringLiteral("power/lockMinutes"), m_lockMinutes);
}

void SettingsBackend::loadDisplays()
{
    m_displays.clear();
    const auto screens = QGuiApplication::screens();
    for (QScreen *s : screens) {
        QVariantMap d;
        d[QStringLiteral("name")] = s->name();
        d[QStringLiteral("resolution")] = QStringLiteral("%1 × %2").arg(s->size().width()).arg(s->size().height());
        d[QStringLiteral("refresh")] = QStringLiteral("%1 Hz").arg(qRound(s->refreshRate()));
        d[QStringLiteral("scale")] = QStringLiteral("%1%").arg(qRound(s->devicePixelRatio() * 100));
        m_displays.append(d);
    }
    emit displaysChanged();
}

void SettingsBackend::loadBattery()
{
    QDir ps(QStringLiteral("/sys/class/power_supply"));
    const QStringList bats = ps.entryList({ QStringLiteral("BAT*") }, QDir::Dirs | QDir::NoDotAndDotDot);
    if (bats.isEmpty()) {
        m_hasBattery = false;
        m_batteryStatus = QStringLiteral("AC Power / Desktop");
        emit powerChanged();
        return;
    }
    m_hasBattery = true;
    const QString p = ps.absoluteFilePath(bats.first());
    QFile cf(p + QStringLiteral("/capacity"));
    if (cf.open(QIODevice::ReadOnly)) m_batteryPercent = cf.readAll().trimmed().toInt();
    QFile sf(p + QStringLiteral("/status"));
    if (sf.open(QIODevice::ReadOnly)) m_batteryStatus = QString::fromUtf8(sf.readAll()).trimmed();
    emit powerChanged();
}

void SettingsBackend::loadAudio()
{
    runCmdAsync(this, QStringLiteral("wpctl"), { QStringLiteral("get-volume"), QStringLiteral("@DEFAULT_AUDIO_SINK@") },
                [this](int code, const QString &out) {
        if (code != 0) return;
        static const QRegularExpression re(QStringLiteral(R"(Volume:\s*([0-9.]+))"));
        const auto m = re.match(out);
        if (m.hasMatch()) {
            m_volume = qBound(0, qRound(m.captured(1).toDouble() * 100.0), 100);
            m_muted = out.contains(QStringLiteral("[MUTED]"));
            emit audioChanged();
        }
    });
    runCmdAsync(this, QStringLiteral("wpctl"), { QStringLiteral("get-volume"), QStringLiteral("@DEFAULT_AUDIO_SOURCE@") },
                [this](int code, const QString &out) {
        if (code == 0) {
            m_micMuted = out.contains(QStringLiteral("[MUTED]"));
            emit audioChanged();
        }
    });
}

void SettingsBackend::loadBrightness()
{
    QDir blDir(QStringLiteral("/sys/class/backlight"));
    m_hasBacklight = blDir.exists() && !blDir.entryList(QDir::Dirs | QDir::NoDotAndDotDot).isEmpty();
    emit displaysChanged();
    if (!m_hasBacklight) return;

    runCmdAsync(this, QStringLiteral("brightnessctl"), { QStringLiteral("-m"), QStringLiteral("info") },
                [this](int code, const QString &out) {
        if (code != 0) return;
        const QStringList parts = out.split(QLatin1Char(','));
        if (parts.size() >= 4) {
            QString pct = parts.at(3);
            pct.remove(QLatin1Char('%'));
            bool ok = false;
            const int v = pct.toInt(&ok);
            if (ok) { m_brightness = qBound(5, v, 100); emit displaysChanged(); }
        }
    });
}

void SettingsBackend::loadNetworkInterfaces()
{
    m_networkInterfaces.clear();
    for (const QNetworkInterface &iface : QNetworkInterface::allInterfaces()) {
        if (iface.flags() & QNetworkInterface::IsLoopBack) continue;
        QString ipv4;
        for (const QNetworkAddressEntry &entry : iface.addressEntries()) {
            if (entry.ip().protocol() == QAbstractSocket::IPv4Protocol) {
                ipv4 = entry.ip().toString();
                break;
            }
        }
        QVariantMap row;
        row[QStringLiteral("name")] = iface.humanReadableName();
        row[QStringLiteral("ip")] = ipv4.isEmpty() ? QStringLiteral("No IPv4") : ipv4;
        row[QStringLiteral("up")] = bool(iface.flags() & QNetworkInterface::IsUp);
        m_networkInterfaces.append(row);
    }
    emit networkChanged();
}

void SettingsBackend::buildSystemInfo()
{
    m_systemInfo[QStringLiteral("distro")] = QStringLiteral("Qwarks 0.1.2 (Charm)");
    m_systemInfo[QStringLiteral("base")] = QStringLiteral("Qwarks OS 0.1.2 (Charm)");
    m_systemInfo[QStringLiteral("kernel")] = QSysInfo::kernelType() + QStringLiteral(" ") + QSysInfo::kernelVersion();
    m_systemInfo[QStringLiteral("arch")] = QSysInfo::currentCpuArchitecture();
    m_systemInfo[QStringLiteral("hostname")] = QHostInfo::localHostName();
    m_systemInfo[QStringLiteral("desktop")] = QStringLiteral("Qwarks Shell · Wayfire (Wayland)");

    // CPU model
    QString cpuModel = QSysInfo::currentCpuArchitecture().toUpper();
    QFile cpuFile(QStringLiteral("/proc/cpuinfo"));
    if (cpuFile.open(QIODevice::ReadOnly | QIODevice::Text)) {
        const QString txt = QString::fromUtf8(cpuFile.readAll());
        for (const QString &line : txt.split(QLatin1Char('\n'))) {
            if (line.startsWith(QStringLiteral("model name")) || line.startsWith(QStringLiteral("Model"))) {
                const int idx = line.indexOf(QLatin1Char(':'));
                if (idx > 0) { cpuModel = line.mid(idx + 1).trimmed(); break; }
            }
        }
    }
    m_systemInfo[QStringLiteral("cpu")] = cpuModel;

    // Memory
    QString ramStr = QStringLiteral("Unknown");
    QFile memFile(QStringLiteral("/proc/meminfo"));
    if (memFile.open(QIODevice::ReadOnly | QIODevice::Text)) {
        const QString txt = QString::fromUtf8(memFile.readAll());
        static const QRegularExpression re(QStringLiteral(R"(MemTotal:\s+(\d+)\s+kB)"));
        const auto m = re.match(txt);
        if (m.hasMatch()) {
            ramStr = formatGiB(m.captured(1).toLongLong() * 1024LL);
        }
    }
    m_systemInfo[QStringLiteral("memory")] = ramStr;

    // Disk
    const QStorageInfo rootDisk = QStorageInfo::root();
    m_systemInfo[QStringLiteral("disk")] = rootDisk.isValid()
        ? QStringLiteral("%1 free of %2").arg(formatGiB(rootDisk.bytesAvailable()), formatGiB(rootDisk.bytesTotal()))
        : QStringLiteral("Unknown");
}

void SettingsBackend::buildShortcutsAndDefaults()
{
    auto addSc = [this](const QString &keys, const QString &desc) {
        QVariantMap m;
        m[QStringLiteral("keys")] = keys;
        m[QStringLiteral("desc")] = desc;
        m_shortcuts.append(m);
    };
    addSc(QStringLiteral("Super + Enter"), QStringLiteral("Open Qwarks Terminal"));
    addSc(QStringLiteral("Super + E"), QStringLiteral("Open Qwarks Files"));
    addSc(QStringLiteral("Super + L"), QStringLiteral("Lock Screen"));
    addSc(QStringLiteral("Super + Tab"), QStringLiteral("Workspace Expo Overview"));
    addSc(QStringLiteral("Super + W"), QStringLiteral("Window Scale Overview"));
    addSc(QStringLiteral("PrintScreen"), QStringLiteral("Open Qwarks Capture"));
    addSc(QStringLiteral("Volume / Brightness Keys"), QStringLiteral("Adjust & Show Frosted OSD"));

    auto addDef = [this](const QString &role, const QString &app) {
        QVariantMap m;
        m[QStringLiteral("role")] = role;
        m[QStringLiteral("app")] = app;
        m_defaultApps.append(m);
    };
    addDef(QStringLiteral("File Manager"), QStringLiteral("qwarks-files"));
    addDef(QStringLiteral("Email Client"), QStringLiteral("Horizon Mail"));
    addDef(QStringLiteral("Terminal"), QStringLiteral("qwarks-terminal"));
    addDef(QStringLiteral("Text & Code Editor"), QStringLiteral("qwarks-editor"));
    addDef(QStringLiteral("Photo Editor"), QStringLiteral("qwarks-photos"));
    addDef(QStringLiteral("Music Player"), QStringLiteral("qwarks-music"));
    addDef(QStringLiteral("Video Player"), QStringLiteral("qwarks-videos"));
    addDef(QStringLiteral("Screenshot & Capture"), QStringLiteral("qwarks-capture"));
    addDef(QStringLiteral("Archive Manager"), QStringLiteral("qwarks-archive"));
}
