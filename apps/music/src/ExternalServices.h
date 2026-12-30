#pragma once

#include <QObject>
#include <QProcess>
#include <QString>
#include <QTimer>
#include <QVariantList>

class ExternalServices : public QObject
{
    Q_OBJECT

    // Live MPRIS2 external players (Spotify, browser tabs, VLC, spotifyd, etc.)
    Q_PROPERTY(QVariantList mprisPlayers READ mprisPlayers NOTIFY mprisChanged)

    // Spotify Connect (librespot) receiver integration
    Q_PROPERTY(bool hasLibrespot READ hasLibrespot CONSTANT)
    Q_PROPERTY(QString librespotPath READ librespotPath CONSTANT)
    Q_PROPERTY(bool librespotRunning READ librespotRunning NOTIFY librespotChanged)
    Q_PROPERTY(QString librespotStatus READ librespotStatus NOTIFY librespotChanged)

public:
    explicit ExternalServices(QObject *parent = nullptr);
    ~ExternalServices() override;

    QVariantList mprisPlayers() const { return m_mprisPlayers; }
    bool hasLibrespot() const { return !m_librespotPath.isEmpty(); }
    QString librespotPath() const { return m_librespotPath; }
    bool librespotRunning() const;
    QString librespotStatus() const { return m_librespotStatus; }

    Q_INVOKABLE void refreshMpris();
    Q_INVOKABLE void mprisAction(const QString &serviceName, const QString &method);

    Q_INVOKABLE void startLibrespot(const QString &deviceName, int bitrate = 320);
    Q_INVOKABLE void stopLibrespot();
    Q_INVOKABLE void openWebService(const QString &url);

signals:
    void mprisChanged();
    void librespotChanged();
    void statusToast(const QString &message, bool isError = false);

private:
    QTimer m_mprisTimer;
    QVariantList m_mprisPlayers;

    QString m_librespotPath;
    QProcess *m_librespotProc = nullptr;
    QString m_librespotStatus = QStringLiteral("Stopped");
};
