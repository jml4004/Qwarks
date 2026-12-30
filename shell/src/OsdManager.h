#pragma once

#include <QObject>
#include <QString>
#include <QTimer>

class SystemBackend;

class OsdManager : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.qwarks.Shell.OSD")

    Q_PROPERTY(bool visible READ visible NOTIFY stateChanged)
    Q_PROPERTY(QString kind READ kind NOTIFY stateChanged)
    Q_PROPERTY(QString title READ title NOTIFY stateChanged)
    Q_PROPERTY(QString subtitle READ subtitle NOTIFY stateChanged)
    Q_PROPERTY(int value READ value NOTIFY stateChanged)
    Q_PROPERTY(bool muted READ muted NOTIFY stateChanged)
    Q_PROPERTY(bool hasProgress READ hasProgress NOTIFY stateChanged)

public:
    explicit OsdManager(SystemBackend *backend, QObject *parent = nullptr);

    void registerDBusService();

    // Lightweight CLI helper invoked via `qwarks-shell --osd <action> [--step N]`
    static int dispatchCliAction(const QString &action, int step = 5);

    bool visible() const { return m_visible; }
    QString kind() const { return m_kind; }
    QString title() const { return m_title; }
    QString subtitle() const { return m_subtitle; }
    int value() const { return m_value; }
    bool muted() const { return m_muted; }
    bool hasProgress() const { return m_hasProgress; }

    // D-Bus & QML callable OSD actions
    Q_SCRIPTABLE void VolumeUp(int step);
    Q_SCRIPTABLE void VolumeDown(int step);
    Q_SCRIPTABLE void ToggleMute();
    Q_SCRIPTABLE void ToggleMicMute();
    Q_SCRIPTABLE void BrightnessUp(int step);
    Q_SCRIPTABLE void BrightnessDown(int step);
    Q_SCRIPTABLE void Show(const QString &kind,
                           const QString &title,
                           const QString &subtitle,
                           int value,
                           bool muted,
                           bool hasProgress);
    Q_SCRIPTABLE void Hide();

signals:
    void stateChanged();

private:
    void showVolumeState();
    void showBrightnessState();
    void showMicState();

    SystemBackend *m_backend = nullptr;
    QTimer m_hideTimer;

    bool m_visible = false;
    QString m_kind = QStringLiteral("volume");
    QString m_title = QStringLiteral("Volume");
    QString m_subtitle = QStringLiteral("68%");
    int m_value = 68;
    bool m_muted = false;
    bool m_hasProgress = true;
};
