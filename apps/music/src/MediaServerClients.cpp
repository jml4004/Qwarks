#include "MediaServerClients.h"

#include <QCryptographicHash>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QRandomGenerator>
#include <QSettings>
#include <QUrl>
#include <QUrlQuery>
#include <QVariantMap>

// ======================== JellyfinClient ========================

JellyfinClient::JellyfinClient(QObject *parent)
    : QObject(parent)
{
    restoreSession();
}

QString JellyfinClient::normalizeUrl(const QString &url) const
{
    QString clean = url.trimmed();
    while (clean.endsWith(QLatin1Char('/'))) {
        clean.chop(1);
    }
    if (!clean.isEmpty() && !clean.startsWith(QStringLiteral("http://")) && !clean.startsWith(QStringLiteral("https://"))) {
        clean.prepend(QStringLiteral("http://"));
    }
    return clean;
}

QString JellyfinClient::authHeader() const
{
    QString h = QStringLiteral("MediaBrowser Client=\"Qwarks Music\", Device=\"Qwarks Desktop\", DeviceId=\"qwarks-music-01\", Version=\"0.1.0\"");
    if (!m_accessToken.isEmpty()) {
        h += QStringLiteral(", Token=\"%1\"").arg(m_accessToken);
    }
    return h;
}

void JellyfinClient::connectWithPassword(const QString &serverUrl, const QString &username, const QString &password)
{
    const QString base = normalizeUrl(serverUrl);
    if (base.isEmpty() || username.trimmed().isEmpty()) {
        m_statusMessage = QStringLiteral("Enter Jellyfin server URL and username");
        emit stateChanged();
        return;
    }

    m_serverUrl = base;
    m_username = username.trimmed();
    m_busy = true;
    m_statusMessage = QStringLiteral("Connecting to Jellyfin...");
    emit stateChanged();

    QNetworkRequest req(QUrl(m_serverUrl + QStringLiteral("/Users/AuthenticateByName")));
    req.setHeader(QNetworkRequest::ContentTypeHeader, QStringLiteral("application/json"));
    req.setRawHeader("X-Emby-Authorization", authHeader().toUtf8());

    QJsonObject body;
    body[QStringLiteral("Username")] = m_username;
    body[QStringLiteral("Pw")] = password;

    auto *reply = m_nam.post(req, QJsonDocument(body).toJson(QJsonDocument::Compact));
    connect(reply, &QNetworkReply::finished, this, [this, reply]() {
        m_busy = false;
        if (reply->error() != QNetworkReply::NoError) {
            m_connected = false;
            m_statusMessage = QStringLiteral("Connection failed: %1").arg(reply->errorString());
            emit statusToast(m_statusMessage, true);
            reply->deleteLater();
            emit stateChanged();
            return;
        }

        const QJsonObject root = QJsonDocument::fromJson(reply->readAll()).object();
        m_accessToken = root.value(QStringLiteral("AccessToken")).toString();
        m_userId = root.value(QStringLiteral("User")).toObject().value(QStringLiteral("Id")).toString();
        reply->deleteLater();

        if (m_accessToken.isEmpty() || m_userId.isEmpty()) {
            m_connected = false;
            m_statusMessage = QStringLiteral("Invalid Jellyfin authentication response");
            emit statusToast(m_statusMessage, true);
            emit stateChanged();
            return;
        }

        m_connected = true;
        m_statusMessage = QStringLiteral("Connected to %1").arg(m_serverUrl);
        saveSession();
        emit stateChanged();
        emit statusToast(QStringLiteral("Connected to Jellyfin"));
        loadAlbums();
    });
}

void JellyfinClient::disconnectServer()
{
    m_connected = false;
    m_accessToken.clear();
    m_userId.clear();
    m_albums.clear();
    m_tracks.clear();
    m_activeAlbumTitle.clear();
    m_statusMessage = QStringLiteral("Disconnected");
    saveSession();
    emit stateChanged();
    emit libraryChanged();
}

void JellyfinClient::loadAlbums(const QString &search)
{
    if (!m_connected) return;
    m_busy = true;
    emit stateChanged();

    QUrl url(m_serverUrl + QStringLiteral("/Users/%1/Items").arg(m_userId));
    QUrlQuery uq;
    uq.addQueryItem(QStringLiteral("IncludeItemTypes"), QStringLiteral("MusicAlbum"));
    uq.addQueryItem(QStringLiteral("Recursive"), QStringLiteral("true"));
    uq.addQueryItem(QStringLiteral("SortBy"), QStringLiteral("SortName"));
    uq.addQueryItem(QStringLiteral("SortOrder"), QStringLiteral("Ascending"));
    uq.addQueryItem(QStringLiteral("Limit"), QStringLiteral("80"));
    if (!search.trimmed().isEmpty()) {
        uq.addQueryItem(QStringLiteral("SearchTerm"), search.trimmed());
    }
    url.setQuery(uq);

    QNetworkRequest req(url);
    req.setRawHeader("X-Emby-Authorization", authHeader().toUtf8());
    auto *reply = m_nam.get(req);
    connect(reply, &QNetworkReply::finished, this, [this, reply]() {
        m_busy = false;
        m_albums.clear();
        if (reply->error() == QNetworkReply::NoError) {
            const QJsonArray items = QJsonDocument::fromJson(reply->readAll()).object().value(QStringLiteral("Items")).toArray();
            for (const QJsonValue &v : items) {
                const QJsonObject o = v.toObject();
                const QString id = o.value(QStringLiteral("Id")).toString();
                QVariantMap alb;
                alb[QStringLiteral("id")] = id;
                alb[QStringLiteral("title")] = o.value(QStringLiteral("Name")).toString();
                alb[QStringLiteral("artist")] = o.value(QStringLiteral("AlbumArtist")).toString();
                alb[QStringLiteral("year")] = o.value(QStringLiteral("ProductionYear")).toInt();
                alb[QStringLiteral("artUrl")] = m_serverUrl + QStringLiteral("/Items/%1/Images/Primary?maxWidth=300&api_key=%2").arg(id, m_accessToken);
                m_albums.append(alb);
            }
        }
        reply->deleteLater();
        emit stateChanged();
        emit libraryChanged();
    });
}

void JellyfinClient::loadAlbumTracks(const QString &albumId, const QString &albumTitle)
{
    if (!m_connected) return;
    m_busy = true;
    m_activeAlbumTitle = albumTitle;
    emit stateChanged();

    QUrl url(m_serverUrl + QStringLiteral("/Users/%1/Items").arg(m_userId));
    QUrlQuery uq;
    uq.addQueryItem(QStringLiteral("ParentId"), albumId);
    uq.addQueryItem(QStringLiteral("IncludeItemTypes"), QStringLiteral("Audio"));
    uq.addQueryItem(QStringLiteral("SortBy"), QStringLiteral("IndexNumber,SortName"));
    url.setQuery(uq);

    QNetworkRequest req(url);
    req.setRawHeader("X-Emby-Authorization", authHeader().toUtf8());
    auto *reply = m_nam.get(req);
    connect(reply, &QNetworkReply::finished, this, [this, reply]() {
        m_busy = false;
        m_tracks.clear();
        if (reply->error() == QNetworkReply::NoError) {
            const QJsonArray items = QJsonDocument::fromJson(reply->readAll()).object().value(QStringLiteral("Items")).toArray();
            for (const QJsonValue &v : items) {
                m_tracks.append(itemToTrack(v.toObject()));
            }
        }
        reply->deleteLater();
        emit stateChanged();
        emit libraryChanged();
    });
}

void JellyfinClient::searchTracks(const QString &query)
{
    if (!m_connected || query.trimmed().isEmpty()) return;
    m_busy = true;
    m_activeAlbumTitle = QStringLiteral("Search: ") + query.trimmed();
    emit stateChanged();

    QUrl url(m_serverUrl + QStringLiteral("/Users/%1/Items").arg(m_userId));
    QUrlQuery uq;
    uq.addQueryItem(QStringLiteral("IncludeItemTypes"), QStringLiteral("Audio"));
    uq.addQueryItem(QStringLiteral("Recursive"), QStringLiteral("true"));
    uq.addQueryItem(QStringLiteral("SearchTerm"), query.trimmed());
    uq.addQueryItem(QStringLiteral("Limit"), QStringLiteral("60"));
    url.setQuery(uq);

    QNetworkRequest req(url);
    req.setRawHeader("X-Emby-Authorization", authHeader().toUtf8());
    auto *reply = m_nam.get(req);
    connect(reply, &QNetworkReply::finished, this, [this, reply]() {
        m_busy = false;
        m_tracks.clear();
        if (reply->error() == QNetworkReply::NoError) {
            const QJsonArray items = QJsonDocument::fromJson(reply->readAll()).object().value(QStringLiteral("Items")).toArray();
            for (const QJsonValue &v : items) {
                m_tracks.append(itemToTrack(v.toObject()));
            }
        }
        reply->deleteLater();
        emit stateChanged();
        emit libraryChanged();
    });
}

QVariantMap JellyfinClient::itemToTrack(const QJsonObject &obj) const
{
    const QString id = obj.value(QStringLiteral("Id")).toString();
    const QString albumId = obj.value(QStringLiteral("AlbumId")).toString();
    QString artist = obj.value(QStringLiteral("AlbumArtist")).toString();
    const QJsonArray artists = obj.value(QStringLiteral("Artists")).toArray();
    if (!artists.isEmpty()) {
        artist = artists.first().toString();
    }

    QVariantMap tr;
    tr[QStringLiteral("title")] = obj.value(QStringLiteral("Name")).toString();
    tr[QStringLiteral("artist")] = artist.isEmpty() ? QStringLiteral("Unknown Artist") : artist;
    tr[QStringLiteral("album")] = obj.value(QStringLiteral("Album")).toString();
    tr[QStringLiteral("streamUrl")] = m_serverUrl + QStringLiteral("/Audio/%1/universal?UserId=%2&api_key=%3&Container=mp3,flac,ogg,opus,aac,m4a,wav&AudioCodec=aac&MaxStreamingBitrate=320000")
        .arg(id, m_userId, m_accessToken);
    const QString artId = albumId.isEmpty() ? id : albumId;
    tr[QStringLiteral("artUrl")] = m_serverUrl + QStringLiteral("/Items/%1/Images/Primary?maxWidth=300&api_key=%2").arg(artId, m_accessToken);
    tr[QStringLiteral("source")] = QStringLiteral("Jellyfin");
    tr[QStringLiteral("isLive")] = false;
    return tr;
}

void JellyfinClient::saveSession()
{
    QSettings cfg(QStringLiteral("Qwarks"), QStringLiteral("qwarks-music"));
    cfg.setValue(QStringLiteral("jellyfin/url"), m_serverUrl);
    cfg.setValue(QStringLiteral("jellyfin/user"), m_username);
    cfg.setValue(QStringLiteral("jellyfin/userId"), m_userId);
    cfg.setValue(QStringLiteral("jellyfin/token"), m_accessToken);
}

void JellyfinClient::restoreSession()
{
    QSettings cfg(QStringLiteral("Qwarks"), QStringLiteral("qwarks-music"));
    m_serverUrl = cfg.value(QStringLiteral("jellyfin/url")).toString();
    m_username = cfg.value(QStringLiteral("jellyfin/user")).toString();
    m_userId = cfg.value(QStringLiteral("jellyfin/userId")).toString();
    m_accessToken = cfg.value(QStringLiteral("jellyfin/token")).toString();
    if (!m_serverUrl.isEmpty() && !m_userId.isEmpty() && !m_accessToken.isEmpty()) {
        m_connected = true;
        m_statusMessage = QStringLiteral("Connected to %1").arg(m_serverUrl);
        loadAlbums();
    }
}

// ======================== SubsonicClient (Navidrome / OpenSubsonic) ========================

SubsonicClient::SubsonicClient(QObject *parent)
    : QObject(parent)
{
    restoreSession();
}

QUrl SubsonicClient::buildApiUrl(const QString &endpoint, const QList<QPair<QString, QString>> &extra) const
{
    QUrl url(m_serverUrl + QStringLiteral("/rest/") + endpoint);
    QUrlQuery uq;
    uq.addQueryItem(QStringLiteral("u"), m_username);
    uq.addQueryItem(QStringLiteral("t"), m_token);
    uq.addQueryItem(QStringLiteral("s"), m_salt);
    uq.addQueryItem(QStringLiteral("v"), QStringLiteral("1.16.1"));
    uq.addQueryItem(QStringLiteral("c"), QStringLiteral("QwarksMusic"));
    uq.addQueryItem(QStringLiteral("f"), QStringLiteral("json"));
    for (const auto &kv : extra) {
        uq.addQueryItem(kv.first, kv.second);
    }
    url.setQuery(uq);
    return url;
}

void SubsonicClient::connectServer(const QString &serverUrl, const QString &username, const QString &password)
{
    QString base = serverUrl.trimmed();
    while (base.endsWith(QLatin1Char('/'))) base.chop(1);
    if (!base.isEmpty() && !base.startsWith(QStringLiteral("http://")) && !base.startsWith(QStringLiteral("https://"))) {
        base.prepend(QStringLiteral("http://"));
    }
    if (base.isEmpty() || username.trimmed().isEmpty()) {
        m_statusMessage = QStringLiteral("Enter Navidrome / Subsonic URL and username");
        emit stateChanged();
        return;
    }

    m_serverUrl = base;
    m_username = username.trimmed();
    m_salt = QString::number(QRandomGenerator::global()->generate64(), 16).left(12);
    m_token = QString::fromLatin1(QCryptographicHash::hash((password + m_salt).toUtf8(), QCryptographicHash::Md5).toHex());
    m_busy = true;
    m_statusMessage = QStringLiteral("Connecting...");
    emit stateChanged();

    auto *reply = m_nam.get(QNetworkRequest(buildApiUrl(QStringLiteral("ping.view"))));
    connect(reply, &QNetworkReply::finished, this, [this, reply]() {
        m_busy = false;
        if (reply->error() != QNetworkReply::NoError) {
            m_connected = false;
            m_statusMessage = QStringLiteral("Connection failed: %1").arg(reply->errorString());
            emit statusToast(m_statusMessage, true);
            reply->deleteLater();
            emit stateChanged();
            return;
        }

        const QJsonObject resp = QJsonDocument::fromJson(reply->readAll()).object().value(QStringLiteral("subsonic-response")).toObject();
        reply->deleteLater();

        if (resp.value(QStringLiteral("status")).toString() != QStringLiteral("ok")) {
            m_connected = false;
            m_statusMessage = resp.value(QStringLiteral("error")).toObject().value(QStringLiteral("message")).toString(QStringLiteral("Authentication failed"));
            emit statusToast(m_statusMessage, true);
            emit stateChanged();
            return;
        }

        m_connected = true;
        m_statusMessage = QStringLiteral("Connected to %1").arg(m_serverUrl);
        saveSession();
        emit stateChanged();
        emit statusToast(QStringLiteral("Connected to Navidrome / Subsonic"));
        loadAlbums();
    });
}

void SubsonicClient::disconnectServer()
{
    m_connected = false;
    m_token.clear();
    m_salt.clear();
    m_albums.clear();
    m_tracks.clear();
    m_activeAlbumTitle.clear();
    m_statusMessage = QStringLiteral("Disconnected");
    saveSession();
    emit stateChanged();
    emit libraryChanged();
}

void SubsonicClient::loadAlbums()
{
    if (!m_connected) return;
    m_busy = true;
    emit stateChanged();

    const QUrl url = buildApiUrl(QStringLiteral("getAlbumList2.view"), {
        { QStringLiteral("type"), QStringLiteral("newest") },
        { QStringLiteral("size"), QStringLiteral("60") }
    });
    auto *reply = m_nam.get(QNetworkRequest(url));
    connect(reply, &QNetworkReply::finished, this, [this, reply]() {
        m_busy = false;
        m_albums.clear();
        if (reply->error() == QNetworkReply::NoError) {
            const QJsonArray arr = QJsonDocument::fromJson(reply->readAll()).object()
                .value(QStringLiteral("subsonic-response")).toObject()
                .value(QStringLiteral("albumList2")).toObject()
                .value(QStringLiteral("album")).toArray();
            for (const QJsonValue &v : arr) {
                const QJsonObject o = v.toObject();
                const QString id = o.value(QStringLiteral("id")).toString();
                const QString coverId = o.value(QStringLiteral("coverArt")).toString();
                QVariantMap alb;
                alb[QStringLiteral("id")] = id;
                alb[QStringLiteral("title")] = o.value(QStringLiteral("name")).toString();
                alb[QStringLiteral("artist")] = o.value(QStringLiteral("artist")).toString();
                alb[QStringLiteral("artUrl")] = coverId.isEmpty() ? QString()
                    : buildApiUrl(QStringLiteral("getCoverArt.view"), {
                        { QStringLiteral("id"), coverId },
                        { QStringLiteral("size"), QStringLiteral("300") }
                    }).toString();
                m_albums.append(alb);
            }
        }
        reply->deleteLater();
        emit stateChanged();
        emit libraryChanged();
    });
}

void SubsonicClient::loadAlbumTracks(const QString &albumId, const QString &albumTitle)
{
    if (!m_connected) return;
    m_busy = true;
    m_activeAlbumTitle = albumTitle;
    emit stateChanged();

    const QUrl url = buildApiUrl(QStringLiteral("getAlbum.view"), { { QStringLiteral("id"), albumId } });
    auto *reply = m_nam.get(QNetworkRequest(url));
    connect(reply, &QNetworkReply::finished, this, [this, reply]() {
        m_busy = false;
        m_tracks.clear();
        if (reply->error() == QNetworkReply::NoError) {
            const QJsonArray songs = QJsonDocument::fromJson(reply->readAll()).object()
                .value(QStringLiteral("subsonic-response")).toObject()
                .value(QStringLiteral("album")).toObject()
                .value(QStringLiteral("song")).toArray();
            for (const QJsonValue &v : songs) {
                m_tracks.append(songToTrack(v.toObject()));
            }
        }
        reply->deleteLater();
        emit stateChanged();
        emit libraryChanged();
    });
}

void SubsonicClient::searchTracks(const QString &query)
{
    if (!m_connected || query.trimmed().isEmpty()) return;
    m_busy = true;
    m_activeAlbumTitle = QStringLiteral("Search: ") + query.trimmed();
    emit stateChanged();

    const QUrl url = buildApiUrl(QStringLiteral("search3.view"), {
        { QStringLiteral("query"), query.trimmed() },
        { QStringLiteral("songCount"), QStringLiteral("50") }
    });
    auto *reply = m_nam.get(QNetworkRequest(url));
    connect(reply, &QNetworkReply::finished, this, [this, reply]() {
        m_busy = false;
        m_tracks.clear();
        if (reply->error() == QNetworkReply::NoError) {
            const QJsonArray songs = QJsonDocument::fromJson(reply->readAll()).object()
                .value(QStringLiteral("subsonic-response")).toObject()
                .value(QStringLiteral("searchResult3")).toObject()
                .value(QStringLiteral("song")).toArray();
            for (const QJsonValue &v : songs) {
                m_tracks.append(songToTrack(v.toObject()));
            }
        }
        reply->deleteLater();
        emit stateChanged();
        emit libraryChanged();
    });
}

QVariantMap SubsonicClient::songToTrack(const QJsonObject &obj) const
{
    const QString id = obj.value(QStringLiteral("id")).toString();
    const QString coverId = obj.value(QStringLiteral("coverArt")).toString();

    QVariantMap tr;
    tr[QStringLiteral("title")] = obj.value(QStringLiteral("title")).toString();
    tr[QStringLiteral("artist")] = obj.value(QStringLiteral("artist")).toString(QStringLiteral("Unknown Artist"));
    tr[QStringLiteral("album")] = obj.value(QStringLiteral("album")).toString();
    tr[QStringLiteral("streamUrl")] = buildApiUrl(QStringLiteral("stream.view"), { { QStringLiteral("id"), id } }).toString();
    tr[QStringLiteral("artUrl")] = coverId.isEmpty() ? QString()
        : buildApiUrl(QStringLiteral("getCoverArt.view"), {
            { QStringLiteral("id"), coverId },
            { QStringLiteral("size"), QStringLiteral("300") }
        }).toString();
    tr[QStringLiteral("source")] = QStringLiteral("Subsonic");
    tr[QStringLiteral("isLive")] = false;
    return tr;
}

void SubsonicClient::saveSession()
{
    QSettings cfg(QStringLiteral("Qwarks"), QStringLiteral("qwarks-music"));
    cfg.setValue(QStringLiteral("subsonic/url"), m_serverUrl);
    cfg.setValue(QStringLiteral("subsonic/user"), m_username);
    cfg.setValue(QStringLiteral("subsonic/salt"), m_salt);
    cfg.setValue(QStringLiteral("subsonic/token"), m_token);
}

void SubsonicClient::restoreSession()
{
    QSettings cfg(QStringLiteral("Qwarks"), QStringLiteral("qwarks-music"));
    m_serverUrl = cfg.value(QStringLiteral("subsonic/url")).toString();
    m_username = cfg.value(QStringLiteral("subsonic/user")).toString();
    m_salt = cfg.value(QStringLiteral("subsonic/salt")).toString();
    m_token = cfg.value(QStringLiteral("subsonic/token")).toString();
    if (!m_serverUrl.isEmpty() && !m_username.isEmpty() && !m_token.isEmpty()) {
        m_connected = true;
        m_statusMessage = QStringLiteral("Connected to %1").arg(m_serverUrl);
        loadAlbums();
    }
}
