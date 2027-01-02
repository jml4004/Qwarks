#pragma once

#include <QObject>
#include <QString>
#include <QStringList>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>

class SettingsBackend : public QObject
{
    Q_OBJECT

    // Appearance & Wayfire compositor preferences
    Q_PROPERTY(bool darkMode READ darkMode WRITE setDarkMode NOTIFY appearanceChanged)
    Q_PROPERTY(QString accentColor READ accentColor WRITE setAccentColor NOTIFY appearanceChanged)
    Q_PROPERTY(int windowOpacity READ windowOpacity WRITE setWindowOpacity NOTIFY appearanceChanged)
    Q_PROPERTY(int blurRadius READ blurRadius WRITE setBlurRadius NOTIFY appearanceChanged)
    Q_PROPERTY(QString wallpaperPath READ wallpaperPath WRITE setWallpaperPath NOTIFY appearanceChanged)

    // Power & Idle (synced with wayfire.ini)
    Q_PROPERTY(int dpmsMinutes READ dpmsMinutes WRITE setDpmsMinutes NOTIFY powerChanged)
    Q_PROPERTY(int lockMinutes READ lockMinutes WRITE setLockMinutes NOTIFY powerChanged)
    Q_PROPERTY(bool hasBattery READ hasBattery NOTIFY powerChanged)
    Q_PROPERTY(int batteryPercent READ batteryPercent NOTIFY powerChanged)
    Q_PROPERTY(QString batteryStatus READ batteryStatus NOTIFY powerChanged)

    // Display & Brightness
    Q_PROPERTY(QVariantList displays READ displays NOTIFY displaysChanged)
    Q_PROPERTY(int brightness READ brightness WRITE setBrightness NOTIFY displaysChanged)
    Q_PROPERTY(bool hasBacklight READ hasBacklight NOTIFY displaysChanged)

    // Audio
    Q_PROPERTY(int volume READ volume WRITE setVolume NOTIFY audioChanged)
    Q_PROPERTY(bool muted READ muted WRITE setMuted NOTIFY audioChanged)
    Q_PROPERTY(bool micMuted READ micMuted WRITE setMicMuted NOTIFY audioChanged)

    // Network & Bluetooth
    Q_PROPERTY(bool wifiEnabled READ wifiEnabled NOTIFY networkChanged)
    Q_PROPERTY(QString activeWifi READ activeWifi NOTIFY networkChanged)
    Q_PROPERTY(QVariantList wifiNetworks READ wifiNetworks NOTIFY networkChanged)
    Q_PROPERTY(QVariantList networkInterfaces READ networkInterfaces NOTIFY networkChanged)
    Q_PROPERTY(bool bluetoothEnabled READ bluetoothEnabled NOTIFY bluetoothChanged)
    Q_PROPERTY(QVariantList bluetoothDevices READ bluetoothDevices NOTIFY bluetoothChanged)

    // Date & Time
    Q_PROPERTY(QString currentTimeText READ currentTimeText NOTIFY dateTimeTicked)
    Q_PROPERTY(QString currentDateText READ currentDateText NOTIFY dateTimeTicked)
    Q_PROPERTY(QString currentDateIso READ currentDateIso NOTIFY dateTimeTicked)
    Q_PROPERTY(QString currentTimeIso READ currentTimeIso NOTIFY dateTimeTicked)
    Q_PROPERTY(QString timeZone READ timeZone NOTIFY dateTimeChanged)
    Q_PROPERTY(bool ntpEnabled READ ntpEnabled NOTIFY dateTimeChanged)
    Q_PROPERTY(bool ntpSynced READ ntpSynced NOTIFY dateTimeChanged)
    Q_PROPERTY(QStringList availableTimeZones READ availableTimeZones NOTIFY dateTimeChanged)

    // System About & Shortcuts
    Q_PROPERTY(QVariantMap systemInfo READ systemInfo CONSTANT)
    Q_PROPERTY(QVariantList shortcuts READ shortcuts CONSTANT)
    Q_PROPERTY(QVariantList defaultApps READ defaultApps CONSTANT)

public:
    explicit SettingsBackend(QObject *parent = nullptr);

    bool darkMode() const { return m_darkMode; }
    void setDarkMode(bool dark);
    QString accentColor() const { return m_accentColor; }
    void setAccentColor(const QString &hex);
    int windowOpacity() const { return m_windowOpacity; }
    void setWindowOpacity(int pct);
    int blurRadius() const { return m_blurRadius; }
    void setBlurRadius(int radius);
    QString wallpaperPath() const { return m_wallpaperPath; }
    void setWallpaperPath(const QString &path);

    int dpmsMinutes() const { return m_dpmsMinutes; }
    void setDpmsMinutes(int mins);
    int lockMinutes() const { return m_lockMinutes; }
    void setLockMinutes(int mins);
    bool hasBattery() const { return m_hasBattery; }
    int batteryPercent() const { return m_batteryPercent; }
    QString batteryStatus() const { return m_batteryStatus; }

    QVariantList displays() const { return m_displays; }
    int brightness() const { return m_brightness; }
    bool hasBacklight() const { return m_hasBacklight; }
    void setBrightness(int pct);

    int volume() const { return m_volume; }
    void setVolume(int pct);
    bool muted() const { return m_muted; }
    void setMuted(bool m);
    bool micMuted() const { return m_micMuted; }
    void setMicMuted(bool m);

    bool wifiEnabled() const { return m_wifiEnabled; }
    QString activeWifi() const { return m_activeWifi; }
    QVariantList wifiNetworks() const { return m_wifiNetworks; }
    QVariantList networkInterfaces() const { return m_networkInterfaces; }
    bool bluetoothEnabled() const { return m_bluetoothEnabled; }
    QVariantList bluetoothDevices() const { return m_bluetoothDevices; }

    QString currentTimeText() const { return m_currentTimeText; }
    QString currentDateText() const { return m_currentDateText; }
    QString currentDateIso() const { return m_currentDateIso; }
    QString currentTimeIso() const { return m_currentTimeIso; }
    QString timeZone() const { return m_timeZone; }
    bool ntpEnabled() const { return m_ntpEnabled; }
    bool ntpSynced() const { return m_ntpSynced; }
    QStringList availableTimeZones() const { return m_availableTimeZones; }

    QVariantMap systemInfo() const { return m_systemInfo; }
    QVariantList shortcuts() const { return m_shortcuts; }
    QVariantList defaultApps() const { return m_defaultApps; }

    Q_INVOKABLE void refreshAll();
    Q_INVOKABLE void scanWifi();
    Q_INVOKABLE void toggleWifi();
    Q_INVOKABLE void connectWifi(const QString &ssid, const QString &password);
    Q_INVOKABLE void disconnectWifi(const QString &ssid);
    Q_INVOKABLE void toggleBluetooth();
    Q_INVOKABLE void refreshBluetooth();
    Q_INVOKABLE void connectBluetooth(const QString &mac);
    Q_INVOKABLE void refreshDateTime();
    Q_INVOKABLE void setNtpEnabled(bool enabled);
    Q_INVOKABLE void setTimeZone(const QString &tz);
    Q_INVOKABLE void setManualDateTime(const QString &dateIso, const QString &timeIso);
    Q_INVOKABLE void applyWayfireSettings();
    Q_INVOKABLE void launchApp(const QString &cmd);

signals:
    void appearanceChanged();
    void powerChanged();
    void displaysChanged();
    void audioChanged();
    void networkChanged();
    void bluetoothChanged();
    void dateTimeChanged();
    void dateTimeTicked();
    void statusToast(const QString &message, bool isError = false);

private:
    void loadSettings();
    void saveSettings();
    void loadDisplays();
    void loadBattery();
    void loadAudio();
    void loadBrightness();
    void loadNetworkInterfaces();
    void loadDateTime();
    void updateClockTick();
    void buildSystemInfo();
    void buildShortcutsAndDefaults();

    bool m_darkMode = true;
    QString m_accentColor = QStringLiteral("#2697FF");
    int m_windowOpacity = 88;
    int m_blurRadius = 5;
    QString m_wallpaperPath = QStringLiteral("/usr/share/backgrounds/qwarks/wallpaper.svg");

    int m_dpmsMinutes = 10;
    int m_lockMinutes = 15;
    bool m_hasBattery = false;
    int m_batteryPercent = 100;
    QString m_batteryStatus = QStringLiteral("Desktop / AC");

    QVariantList m_displays;
    int m_brightness = 80;
    bool m_hasBacklight = false;

    int m_volume = 70;
    bool m_muted = false;
    bool m_micMuted = false;

    bool m_wifiEnabled = true;
    QString m_activeWifi = QStringLiteral("Not connected");
    QVariantList m_wifiNetworks;
    QVariantList m_networkInterfaces;

    bool m_bluetoothEnabled = false;
    QVariantList m_bluetoothDevices;

    QTimer m_clockTimer;
    QString m_currentTimeText;
    QString m_currentDateText;
    QString m_currentDateIso;
    QString m_currentTimeIso;
    QString m_timeZone;
    bool m_ntpEnabled = true;
    bool m_ntpSynced = false;
    QStringList m_availableTimeZones;

    QVariantMap m_systemInfo;
    QVariantList m_shortcuts;
    QVariantList m_defaultApps;
};
