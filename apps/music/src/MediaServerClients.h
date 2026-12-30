#pragma once

#include <QNetworkAccessManager>
#include <QObject>
#include <QString>
#include <QVariantList>

class JellyfinClient : public QObject
{
    Q_OBJECT

    Q_PROPERTY(QString serverUrl READ serverUrl NOTIFY stateChanged)
    Q_PROPERTY(QString username READ username NOTIFY stateChanged)
    Q_PROPERTY(bool connected READ connected NOTIFY stateChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY stateChanged)
    Q_PROPERTY(QString statusMessage READ statusMessage NOTIFY stateChanged)
    Q_PROPERTY(QVariantList albums READ albums NOTIFY libraryChanged)
    Q_PROPERTY(QVariantList tracks READ tracks NOTIFY libraryChanged)
    Q_PROPERTY(QString activeAlbumTitle READ activeAlbumTitle NOTIFY libraryChanged)

public:
    explicit JellyfinClient(QObject *parent = nullptr);

    QString serverUrl() const { return m_serverUrl; }
    QString username() const { return m_username; }
    bool connected() const { return m_connected; }
    bool busy() const { return m_busy; }
    QString statusMessage() const { return m_statusMessage; }
    QVariantList albums() const { return m_albums; }
    QVariantList tracks() const { return m_tracks; }
    QString activeAlbumTitle() const { return m_activeAlbumTitle; }

    Q_INVOKABLE void connectWithPassword(const QString &serverUrl, const QString &username, const QString &password);
    Q_INVOKABLE void disconnectServer();
    Q_INVOKABLE void loadAlbums(const QString &search = QString());
    Q_INVOKABLE void loadAlbumTracks(const QString &albumId, const QString &albumTitle);
    Q_INVOKABLE void searchTracks(const QString &query);

signals:
    void stateChanged();
    void libraryChanged();
    void statusToast(const QString &message, bool isError = false);

private:
    QString authHeader() const;
    QString normalizeUrl(const QString &url) const;
    void saveSession();
    void restoreSession();
    QVariantMap itemToTrack(const QJsonObject &obj) const;

    QNetworkAccessManager m_nam;
    QString m_serverUrl;
    QString m_username;
    QString m_userId;
    QString m_accessToken;
    bool m_connected = false;
    bool m_busy = false;
    QString m_statusMessage;
    QVariantList m_albums;
    QVariantList m_tracks;
    QString m_activeAlbumTitle;
};

class SubsonicClient : public QObject
{
    Q_OBJECT

    Q_PROPERTY(QString serverUrl READ serverUrl NOTIFY stateChanged)
    Q_PROPERTY(QString username READ username NOTIFY stateChanged)
    Q_PROPERTY(bool connected READ connected NOTIFY stateChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY stateChanged)
    Q_PROPERTY(QString statusMessage READ statusMessage NOTIFY stateChanged)
    Q_PROPERTY(QVariantList albums READ albums NOTIFY libraryChanged)
    Q_PROPERTY(QVariantList tracks READ tracks NOTIFY libraryChanged)
    Q_PROPERTY(QString activeAlbumTitle READ activeAlbumTitle NOTIFY libraryChanged)

public:
    explicit SubsonicClient(QObject *parent = nullptr);

    QString serverUrl() const { return m_serverUrl; }
    QString username() const { return m_username; }
    bool connected() const { return m_connected; }
    bool busy() const { return m_busy; }
    QString statusMessage() const { return m_statusMessage; }
    QVariantList albums() const { return m_albums; }
    QVariantList tracks() const { return m_tracks; }
    QString activeAlbumTitle() const { return m_activeAlbumTitle; }

    Q_INVOKABLE void connectServer(const QString &serverUrl, const QString &username, const QString &password);
    Q_INVOKABLE void disconnectServer();
    Q_INVOKABLE void loadAlbums();
    Q_INVOKABLE void loadAlbumTracks(const QString &albumId, const QString &albumTitle);
    Q_INVOKABLE void searchTracks(const QString &query);

signals:
    void stateChanged();
    void libraryChanged();
    void statusToast(const QString &message, bool isError = false);

private:
    QUrl buildApiUrl(const QString &endpoint, const QList<QPair<QString, QString>> &extra = {}) const;
    QVariantMap songToTrack(const QJsonObject &obj) const;
    void saveSession();
    void restoreSession();

    QNetworkAccessManager m_nam;
    QString m_serverUrl;
    QString m_username;
    QString m_salt;
    QString m_token;
    bool m_connected = false;
    bool m_busy = false;
    QString m_statusMessage;
    QVariantList m_albums;
    QVariantList m_tracks;
    QString m_activeAlbumTitle;
};
