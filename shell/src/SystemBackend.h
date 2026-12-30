#pragma once

#include <QElapsedTimer>
#include <QObject>
#include <QProcess>
#include <QString>
#include <QTimer>

class SystemBackend : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString timeString READ timeString NOTIFY clockChanged)
    Q_PROPERTY(QString dateString READ dateString NOTIFY clockChanged)
    Q_PROPERTY(QString fullDateString READ fullDateString NOTIFY clockChanged)
    Q_PROPERTY(QString username READ username CONSTANT)
    Q_PROPERTY(QString hostname READ hostname CONSTANT)

    Q_PROPERTY(int volume READ volume NOTIFY audioChanged)
    Q_PROPERTY(bool muted READ muted NOTIFY audioChanged)
    Q_PROPERTY(bool micMuted READ micMuted NOTIFY micChanged)
    Q_PROPERTY(int brightness READ brightness NOTIFY brightnessChanged)

    Q_PROPERTY(bool wifiEnabled READ wifiEnabled NOTIFY networkChanged)
    Q_PROPERTY(QString wifiSsid READ wifiSsid NOTIFY networkChanged)
    Q_PROPERTY(bool bluetoothEnabled READ bluetoothEnabled NOTIFY bluetoothChanged)
    Q_PROPERTY(bool doNotDisturb READ doNotDisturb WRITE setDoNotDisturb NOTIFY doNotDisturbChanged)

    Q_PROPERTY(bool hasBattery READ hasBattery NOTIFY batteryChanged)
    Q_PROPERTY(int batteryPercent READ batteryPercent NOTIFY batteryChanged)
    Q_PROPERTY(bool batteryCharging READ batteryCharging NOTIFY batteryChanged)

public:
    explicit SystemBackend(bool previewMode, QObject *parent = nullptr);
    ~SystemBackend() override;

    QString timeString() const { return m_timeString; }
    QString dateString() const { return m_dateString; }
    QString fullDateString() const { return m_fullDateString; }
    QString username() const { return m_username; }
    QString hostname() const { return m_hostname; }

    int volume() const { return m_volume; }
    bool muted() const { return m_muted; }
    bool micMuted() const { return m_micMuted; }
    int brightness() const { return m_brightness; }

    bool wifiEnabled() const { return m_wifiEnabled; }
    QString wifiSsid() const { return m_wifiSsid; }
    bool bluetoothEnabled() const { return m_bluetoothEnabled; }
    bool doNotDisturb() const { return m_doNotDisturb; }
    void setDoNotDisturb(bool enabled);

    bool hasBattery() const { return m_hasBattery; }
    int batteryPercent() const { return m_batteryPercent; }
    bool batteryCharging() const { return m_batteryCharging; }

    Q_INVOKABLE void setVolume(int value);
    Q_INVOKABLE void adjustVolume(int delta);
    Q_INVOKABLE void toggleMute();
    Q_INVOKABLE void toggleMicMute();
    Q_INVOKABLE void setBrightness(int value);
    Q_INVOKABLE void adjustBrightness(int delta);
    Q_INVOKABLE void toggleWifi();
    Q_INVOKABLE void toggleBluetooth();
    Q_INVOKABLE void powerAction(const QString &action);

signals:
    void clockChanged();
    void audioChanged();
    void externalAudioChanged();
    void micChanged();
    void externalMicChanged();
    void brightnessChanged();
    void networkChanged();
    void bluetoothChanged();
    void doNotDisturbChanged();
    void batteryChanged();
    void statusToast(const QString &message);

private:
    void startAudioMonitor();
    void updateClock();
    void pollSystemStatus();
    void pollAudio();
    void pollAudioViaPactl();
    void applyPolledAudio(int vol, bool muted);
    void applyPolledMic(bool micMuted);
    void pollBrightness();
    void pollNetwork();
    void pollBluetooth();
    void pollBattery();

    bool m_previewMode = false;
    QTimer m_clockTimer;
    QTimer m_statusTimer;
    QTimer m_audioEventDebounce;
    QProcess *m_audioMonitor = nullptr;
    QElapsedTimer m_selfAudioTimer;
    QElapsedTimer m_selfMicTimer;

    bool m_hasPolledAudio = false;
    int m_lastPolledVolume = -1;
    bool m_lastPolledMuted = false;
    bool m_hasPolledMic = false;
    bool m_lastPolledMicMuted = false;

    QString m_timeString;
    QString m_dateString;
    QString m_fullDateString;
    QString m_username;
    QString m_hostname;

    int m_volume = 68;
    bool m_muted = false;
    bool m_micMuted = false;
    int m_brightness = 80;

    bool m_wifiEnabled = true;
    QString m_wifiSsid = QStringLiteral("Connected");
    bool m_bluetoothEnabled = false;
    bool m_doNotDisturb = false;

    bool m_hasBattery = false;
    int m_batteryPercent = 100;
    bool m_batteryCharging = false;
};
