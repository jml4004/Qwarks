#include "MusicEngine.h"

#include <QDir>
#include <QDirIterator>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QMediaMetaData>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QRandomGenerator>
#include <QSettings>
#include <QStandardPaths>
#include <QUrl>
#include <QUrlQuery>
#include <algorithm>

namespace {

bool isAudioExtension(const QString &ext)
{
    static const QStringList exts = {
        QStringLiteral("mp3"), QStringLiteral("flac"), QStringLiteral("ogg"),
        QStringLiteral("opus"), QStringLiteral("m4a"), QStringLiteral("aac"),
        QStringLiteral("wav"), QStringLiteral("wma"), QStringLiteral("oga")
    };
    return exts.contains(ext.toLower());
}

QString findFolderCover(const QString &dirPath)
{
    static const QStringList coverNames = {
        QStringLiteral("cover.jpg"), QStringLiteral("cover.png"),
        QStringLiteral("folder.jpg"), QStringLiteral("folder.png"),
        QStringLiteral("front.jpg"), QStringLiteral("front.png"),
        QStringLiteral("album.jpg"), QStringLiteral("album.png")
    };
    QDir d(dirPath);
    for (const QString &c : coverNames) {
        if (d.exists(c)) {
            return QUrl::fromLocalFile(d.absoluteFilePath(c)).toString();
        }
    }
    return {};
}

} // namespace

MusicEngine::MusicEngine(QObject *parent)
    : QObject(parent)
{
    m_player.setAudioOutput(&m_audioOut);
    m_audioOut.setVolume(m_volume / 100.0f);

    connect(&m_player, &QMediaPlayer::playbackStateChanged, this, &MusicEngine::playbackChanged);
    connect(&m_player, &QMediaPlayer::positionChanged, this, &MusicEngine::positionChanged);
    connect(&m_player, &QMediaPlayer::durationChanged, this, &MusicEngine::durationChanged);

    connect(&m_player, &QMediaPlayer::mediaStatusChanged, this, [this](QMediaPlayer::MediaStatus st) {
        const bool buf = (st == QMediaPlayer::LoadingMedia || st == QMediaPlayer::BufferingMedia || st == QMediaPlayer::StalledMedia);
        if (buf != m_buffering) {
            m_buffering = buf;
            emit playbackChanged();
        }
        if (st == QMediaPlayer::EndOfMedia) {
            if (m_repeatMode == QStringLiteral("one")) {
                m_player.setPosition(0);
                m_player.play();
            } else {
                next();
            }
        }
    });

    connect(&m_player, &QMediaPlayer::errorOccurred, this, [this](QMediaPlayer::Error, const QString &errStr) {
        if (!errStr.isEmpty()) {
            emit statusToast(QStringLiteral("Playback error: %1").arg(errStr), true);
        }
    });

    connect(&m_player, &QMediaPlayer::metaDataChanged, this, [this]() {
        if (m_currentTrack.isEmpty()) {
            return;
        }
        const QMediaMetaData md = m_player.metaData();
        bool changed = false;
        const QString title = md.stringValue(QMediaMetaData::Title).trimmed();
        const QString artist = md.stringValue(QMediaMetaData::ContributingArtist).trimmed();
        const QString album = md.stringValue(QMediaMetaData::AlbumTitle).trimmed();

        if (!title.isEmpty() && title != m_currentTrack.value(QStringLiteral("title")).toString()) {
            // For live radio, put ICY stream title in subtitle/artist line so station name stays clear
            if (isLiveStream()) {
                m_currentTrack[QStringLiteral("artist")] = title;
            } else {
                m_currentTrack[QStringLiteral("title")] = title;
            }
            changed = true;
        }
        if (!artist.isEmpty() && !isLiveStream()) {
            m_currentTrack[QStringLiteral("artist")] = artist;
            changed = true;
        }
        if (!album.isEmpty() && !isLiveStream()) {
            m_currentTrack[QStringLiteral("album")] = album;
            changed = true;
        }
        if (changed) {
            emit currentTrackChanged();
        }
    });

    initCuratedStations();
    loadSettings();
    rescanLocalLibrary();
}

bool MusicEngine::playing() const
{
    return m_player.playbackState() == QMediaPlayer::PlayingState;
}

QString MusicEngine::positionText() const
{
    return formatMs(m_player.position());
}

QString MusicEngine::durationText() const
{
    if (isLiveStream()) {
        return QStringLiteral("LIVE");
    }
    return formatMs(m_player.duration());
}

void MusicEngine::setVolume(int vol)
{
    vol = qBound(0, vol, 100);
    if (m_volume == vol) return;
    m_volume = vol;
    m_audioOut.setVolume(vol / 100.0f);
    emit volumeChanged();
}

void MusicEngine::setMuted(bool m)
{
    if (m_muted == m) return;
    m_muted = m;
    m_audioOut.setMuted(m);
    emit volumeChanged();
}

void MusicEngine::setShuffle(bool s)
{
    if (m_shuffle == s) return;
    m_shuffle = s;
    emit playbackModeChanged();
}

void MusicEngine::setRepeatMode(const QString &mode)
{
    if (m_repeatMode == mode) return;
    m_repeatMode = mode;
    emit playbackModeChanged();
}

void MusicEngine::playTrackList(const QVariantList &tracks, int startIndexPos)
{
    if (tracks.isEmpty()) return;
    m_queue = tracks;
    emit queueChanged();
    startIndex(qBound(0, startIndexPos, m_queue.size() - 1));
}

void MusicEngine::playSingle(const QVariantMap &track)
{
    if (track.isEmpty()) return;
    m_queue = { track };
    emit queueChanged();
    startIndex(0);
}

void MusicEngine::enqueueTrack(const QVariantMap &track)
{
    if (track.isEmpty()) return;
    m_queue.append(track);
    emit queueChanged();
    emit statusToast(QStringLiteral("Added '%1' to queue").arg(track.value(QStringLiteral("title")).toString()));
    if (m_queueIndex < 0) {
        startIndex(0);
    }
}

void MusicEngine::playQueueIndex(int index)
{
    if (index < 0 || index >= m_queue.size()) return;
    startIndex(index);
}

void MusicEngine::removeFromQueue(int index)
{
    if (index < 0 || index >= m_queue.size()) return;
    m_queue.removeAt(index);
    if (index < m_queueIndex) {
        --m_queueIndex;
    } else if (index == m_queueIndex) {
        if (m_queue.isEmpty()) {
            stop();
            m_queueIndex = -1;
        } else {
            startIndex(qMin(index, m_queue.size() - 1));
            return;
        }
    }
    emit queueChanged();
}

void MusicEngine::clearQueue()
{
    stop();
    m_queue.clear();
    m_queueIndex = -1;
    m_currentTrack.clear();
    emit queueChanged();
    emit currentTrackChanged();
}

void MusicEngine::togglePlayPause()
{
    if (m_player.playbackState() == QMediaPlayer::PlayingState) {
        m_player.pause();
    } else if (m_player.playbackState() == QMediaPlayer::PausedState) {
        m_player.play();
    } else if (!m_queue.isEmpty()) {
        startIndex(qMax(0, m_queueIndex));
    }
}

void MusicEngine::stop()
{
    m_player.stop();
}

void MusicEngine::next()
{
    if (m_queue.isEmpty()) return;
    if (m_shuffle && m_queue.size() > 1) {
        int nextIdx = m_queueIndex;
        while (nextIdx == m_queueIndex) {
            nextIdx = QRandomGenerator::global()->bounded(m_queue.size());
        }
        startIndex(nextIdx);
        return;
    }

    if (m_queueIndex + 1 < m_queue.size()) {
        startIndex(m_queueIndex + 1);
    } else if (m_repeatMode == QStringLiteral("all")) {
        startIndex(0);
    } else {
        m_player.stop();
    }
}

void MusicEngine::previous()
{
    if (m_queue.isEmpty()) return;
    if (!isLiveStream() && m_player.position() > 3500) {
        m_player.setPosition(0);
        return;
    }
    if (m_queueIndex > 0) {
        startIndex(m_queueIndex - 1);
    } else if (m_repeatMode == QStringLiteral("all")) {
        startIndex(m_queue.size() - 1);
    }
}

void MusicEngine::seek(qint64 ms)
{
    if (!isLiveStream() && m_player.isSeekable()) {
        m_player.setPosition(qBound(qint64(0), ms, m_player.duration()));
    }
}

void MusicEngine::cycleRepeatMode()
{
    if (m_repeatMode == QStringLiteral("off")) setRepeatMode(QStringLiteral("all"));
    else if (m_repeatMode == QStringLiteral("all")) setRepeatMode(QStringLiteral("one"));
    else setRepeatMode(QStringLiteral("off"));
}

void MusicEngine::startIndex(int index)
{
    if (index < 0 || index >= m_queue.size()) return;
    m_queueIndex = index;
    m_currentTrack = m_queue.at(index).toMap();
    const QString rawUrl = m_currentTrack.value(QStringLiteral("streamUrl")).toString();

    QUrl url;
    if (rawUrl.startsWith(QStringLiteral("http://")) || rawUrl.startsWith(QStringLiteral("https://")) || rawUrl.startsWith(QStringLiteral("file://"))) {
        url = QUrl(rawUrl);
    } else {
        url = QUrl::fromLocalFile(rawUrl);
    }

    m_player.stop();
    m_player.setSource(url);
    m_player.play();

    emit queueChanged();
    emit currentTrackChanged();
    emit playbackChanged();
}

void MusicEngine::rescanLocalLibrary()
{
    m_localTracks.clear();

    QHash<QString, QString> coverCache;
    for (const QString &folder : m_libraryFolders) {
        if (!QFileInfo::exists(folder)) {
            continue;
        }
        QDirIterator it(folder, QDir::Files, QDirIterator::Subdirectories);
        while (it.hasNext()) {
            const QString filePath = it.next();
            const QFileInfo fi(filePath);
            if (!isAudioExtension(fi.suffix())) {
                continue;
            }

            const QString dirPath = fi.absolutePath();
            if (!coverCache.contains(dirPath)) {
                coverCache.insert(dirPath, findFolderCover(dirPath));
            }

            QString title = fi.completeBaseName();
            QString artist = fi.dir().dirName();
            QString album = fi.dir().dirName();

            // Clean "Artist - Title" filename convention if present
            const int dash = title.indexOf(QStringLiteral(" - "));
            if (dash > 0) {
                artist = title.left(dash).trimmed();
                title = title.mid(dash + 3).trimmed();
            }

            QVariantMap track;
            track[QStringLiteral("title")] = title;
            track[QStringLiteral("artist")] = artist;
            track[QStringLiteral("album")] = album;
            track[QStringLiteral("format")] = fi.suffix().toUpper();
            track[QStringLiteral("streamUrl")] = fi.absoluteFilePath();
            track[QStringLiteral("artUrl")] = coverCache.value(dirPath);
            track[QStringLiteral("source")] = QStringLiteral("Local");
            track[QStringLiteral("isLive")] = false;
            m_localTracks.append(track);
        }
    }

    std::sort(m_localTracks.begin(), m_localTracks.end(), [](const QVariant &a, const QVariant &b) {
        return a.toMap().value(QStringLiteral("title")).toString()
            .compare(b.toMap().value(QStringLiteral("title")).toString(), Qt::CaseInsensitive) < 0;
    });

    emit localLibraryChanged();
}

void MusicEngine::addLibraryFolder(const QString &dirPath)
{
    const QString clean = QDir::cleanPath(dirPath);
    if (clean.isEmpty() || !QFileInfo::exists(clean)) return;
    if (!m_libraryFolders.contains(clean)) {
        m_libraryFolders.append(clean);
        saveLibraryFolders();
        rescanLocalLibrary();
        emit statusToast(QStringLiteral("Added folder '%1'").arg(QFileInfo(clean).fileName()));
    }
}

void MusicEngine::removeLibraryFolder(const QString &dirPath)
{
    if (m_libraryFolders.removeAll(dirPath) > 0) {
        saveLibraryFolders();
        rescanLocalLibrary();
    }
}

QString MusicEngine::homeDir() const { return QDir::homePath(); }

QString MusicEngine::musicDir() const
{
    const QString m = QStandardPaths::writableLocation(QStandardPaths::MusicLocation);
    return QFileInfo::exists(m) ? m : QDir::homePath();
}

QString MusicEngine::parentDir(const QString &dirPath) const
{
    QDir d(dirPath.isEmpty() ? QDir::homePath() : dirPath);
    if (d.cdUp()) return d.absolutePath();
    return d.absolutePath();
}

QVariantList MusicEngine::quickPlaces() const
{
    QVariantList list;
    auto add = [&](const QString &name, const QString &path) {
        if (!path.isEmpty() && QFileInfo::exists(path)) {
            QVariantMap m;
            m[QStringLiteral("name")] = name;
            m[QStringLiteral("path")] = QDir::cleanPath(path);
            list.append(m);
        }
    };
    add(QStringLiteral("Music"), QStandardPaths::writableLocation(QStandardPaths::MusicLocation));
    add(QStringLiteral("Home"), QDir::homePath());
    add(QStringLiteral("Downloads"), QStandardPaths::writableLocation(QStandardPaths::DownloadLocation));
    return list;
}

QVariantList MusicEngine::listSubdirectories(const QString &dirPath) const
{
    QVariantList list;
    QDir d(dirPath.isEmpty() ? QDir::homePath() : dirPath);
    if (!d.exists()) return list;
    const QFileInfoList dirs = d.entryInfoList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name | QDir::IgnoreCase);
    for (const QFileInfo &fi : dirs) {
        QVariantMap m;
        m[QStringLiteral("name")] = fi.fileName();
        m[QStringLiteral("path")] = fi.absoluteFilePath();
        list.append(m);
    }
    return list;
}

void MusicEngine::searchRadioBrowser(const QString &query)
{
    const QString q = query.trimmed();
    m_radioSearching = true;
    emit radioSearchChanged();

    QUrl url(QStringLiteral("https://de1.api.radio-browser.info/json/stations/search"));
    QUrlQuery uq;
    if (!q.isEmpty()) {
        uq.addQueryItem(QStringLiteral("name"), q);
    } else {
        uq.addQueryItem(QStringLiteral("tag"), QStringLiteral("electronic"));
    }
    uq.addQueryItem(QStringLiteral("limit"), QStringLiteral("35"));
    uq.addQueryItem(QStringLiteral("hidebroken"), QStringLiteral("true"));
    uq.addQueryItem(QStringLiteral("order"), QStringLiteral("votes"));
    uq.addQueryItem(QStringLiteral("reverse"), QStringLiteral("true"));
    url.setQuery(uq);

    QNetworkRequest req(url);
    req.setHeader(QNetworkRequest::UserAgentHeader, QStringLiteral("QwarksMusic/0.1.0"));
    auto *reply = m_nam.get(req);
    connect(reply, &QNetworkReply::finished, this, [this, reply]() {
        m_radioSearching = false;
        m_radioSearchResults.clear();

        if (reply->error() == QNetworkReply::NoError) {
            const QJsonDocument doc = QJsonDocument::fromJson(reply->readAll());
            for (const QJsonValue &val : doc.array()) {
                const QJsonObject obj = val.toObject();
                const QString streamUrl = obj.value(QStringLiteral("url_resolved")).toString().trimmed();
                const QString name = obj.value(QStringLiteral("name")).toString().trimmed();
                if (streamUrl.isEmpty() || name.isEmpty()) continue;

                QVariantMap st;
                st[QStringLiteral("title")] = name;
                const QString country = obj.value(QStringLiteral("countrycode")).toString();
                const QString tags = obj.value(QStringLiteral("tags")).toString().section(QLatin1Char(','), 0, 2);
                const int kbps = obj.value(QStringLiteral("bitrate")).toInt();
                st[QStringLiteral("artist")] = QStringLiteral("%1%2%3")
                    .arg(tags.isEmpty() ? QStringLiteral("Internet Radio") : tags)
                    .arg(country.isEmpty() ? QString() : (QStringLiteral(" · ") + country))
                    .arg(kbps > 0 ? QStringLiteral(" · %1 kbps").arg(kbps) : QString());
                st[QStringLiteral("album")] = QStringLiteral("Internet Radio");
                st[QStringLiteral("streamUrl")] = streamUrl;
                st[QStringLiteral("artUrl")] = obj.value(QStringLiteral("favicon")).toString();
                st[QStringLiteral("source")] = QStringLiteral("Radio");
                st[QStringLiteral("isLive")] = true;
                m_radioSearchResults.append(st);
            }
        } else {
            emit statusToast(QStringLiteral("Radio search failed: %1").arg(reply->errorString()), true);
        }

        reply->deleteLater();
        emit radioSearchChanged();
    });
}

void MusicEngine::addCustomStation(const QString &name, const QString &url, const QString &genre)
{
    const QString n = name.trimmed();
    const QString u = url.trimmed();
    if (n.isEmpty() || (!u.startsWith(QStringLiteral("http://")) && !u.startsWith(QStringLiteral("https://")))) {
        emit statusToast(QStringLiteral("Enter a station name and http(s):// stream URL"), true);
        return;
    }

    QVariantMap st;
    st[QStringLiteral("title")] = n;
    st[QStringLiteral("artist")] = genre.trimmed().isEmpty() ? QStringLiteral("Custom Stream") : genre.trimmed();
    st[QStringLiteral("album")] = QStringLiteral("Internet Radio");
    st[QStringLiteral("streamUrl")] = u;
    st[QStringLiteral("artUrl")] = QString();
    st[QStringLiteral("source")] = QStringLiteral("Radio");
    st[QStringLiteral("isLive")] = true;

    m_favoriteStations.prepend(st);
    saveFavoriteStations();
    emit radioFavoritesChanged();
    emit statusToast(QStringLiteral("Saved station '%1'").arg(n));
}

void MusicEngine::toggleFavoriteStation(const QVariantMap &station)
{
    const QString url = station.value(QStringLiteral("streamUrl")).toString();
    if (url.isEmpty()) return;

    for (int i = 0; i < m_favoriteStations.size(); ++i) {
        if (m_favoriteStations.at(i).toMap().value(QStringLiteral("streamUrl")).toString() == url) {
            m_favoriteStations.removeAt(i);
            saveFavoriteStations();
            emit radioFavoritesChanged();
            emit statusToast(QStringLiteral("Removed from Radio Favorites"));
            return;
        }
    }

    m_favoriteStations.prepend(station);
    saveFavoriteStations();
    emit radioFavoritesChanged();
    emit statusToast(QStringLiteral("Saved to Radio Favorites"));
}

bool MusicEngine::isFavoriteStation(const QString &streamUrl) const
{
    for (const QVariant &v : m_favoriteStations) {
        if (v.toMap().value(QStringLiteral("streamUrl")).toString() == streamUrl) {
            return true;
        }
    }
    return false;
}

void MusicEngine::initCuratedStations()
{
    auto makeStation = [](const QString &name, const QString &genre, const QString &url) {
        QVariantMap st;
        st[QStringLiteral("title")] = name;
        st[QStringLiteral("artist")] = genre;
        st[QStringLiteral("album")] = QStringLiteral("Internet Radio");
        st[QStringLiteral("streamUrl")] = url;
        st[QStringLiteral("artUrl")] = QString();
        st[QStringLiteral("source")] = QStringLiteral("Radio");
        st[QStringLiteral("isLive")] = true;
        return st;
    };

    m_curatedStations = {
        makeStation(QStringLiteral("SomaFM Groove Salad"), QStringLiteral("Ambient · Downtempo · Chill"), QStringLiteral("https://ice1.somafm.com/groovesalad-128-mp3")),
        makeStation(QStringLiteral("SomaFM Def Con Radio"), QStringLiteral("Electronic · Hacker · Focus"), QStringLiteral("https://ice1.somafm.com/defcon-128-mp3")),
        makeStation(QStringLiteral("SomaFM Drone Zone"), QStringLiteral("Atmospheric · Deep Ambient"), QStringLiteral("https://ice1.somafm.com/dronezone-128-mp3")),
        makeStation(QStringLiteral("SomaFM Indie Pop Rocks!"), QStringLiteral("Indie · Alternative"), QStringLiteral("https://ice1.somafm.com/indiepop-128-mp3")),
        makeStation(QStringLiteral("Radio Paradise Main"), QStringLiteral("Eclectic · Rock · World · FLAC/AAC"), QStringLiteral("https://stream.radioparadise.com/aac-320")),
        makeStation(QStringLiteral("Radio Paradise Mellow"), QStringLiteral("Mellow · Acoustic · Chill"), QStringLiteral("https://stream.radioparadise.com/mellow-320")),
        makeStation(QStringLiteral("Nightride FM"), QStringLiteral("Synthwave · Retrowave"), QStringLiteral("https://stream.nightride.fm/nightride.m4a")),
        makeStation(QStringLiteral("FIP Radio France"), QStringLiteral("Eclectic · Jazz · Groove · Paris"), QStringLiteral("https://icecast.radiofrance.fr/fip-midfi.mp3")),
    };
}

void MusicEngine::loadSettings()
{
    QSettings cfg(QStringLiteral("Qwarks"), QStringLiteral("qwarks-music"));
    m_libraryFolders = cfg.value(QStringLiteral("libraryFolders")).toStringList();
    if (m_libraryFolders.isEmpty()) {
        const QString defMusic = QStandardPaths::writableLocation(QStandardPaths::MusicLocation);
        if (!defMusic.isEmpty()) {
            m_libraryFolders.append(defMusic);
        }
    }

    const QByteArray favJson = cfg.value(QStringLiteral("favoriteStationsJson")).toByteArray();
    if (!favJson.isEmpty()) {
        const QJsonDocument doc = QJsonDocument::fromJson(favJson);
        for (const QJsonValue &v : doc.array()) {
            m_favoriteStations.append(v.toObject().toVariantMap());
        }
    }
}

void MusicEngine::saveLibraryFolders()
{
    QSettings cfg(QStringLiteral("Qwarks"), QStringLiteral("qwarks-music"));
    cfg.setValue(QStringLiteral("libraryFolders"), m_libraryFolders);
}

void MusicEngine::saveFavoriteStations()
{
    QJsonArray arr;
    for (const QVariant &v : m_favoriteStations) {
        arr.append(QJsonObject::fromVariantMap(v.toMap()));
    }
    QSettings cfg(QStringLiteral("Qwarks"), QStringLiteral("qwarks-music"));
    cfg.setValue(QStringLiteral("favoriteStationsJson"), QJsonDocument(arr).toJson(QJsonDocument::Compact));
}

QString MusicEngine::formatMs(qint64 ms)
{
    if (ms <= 0) return QStringLiteral("0:00");
    const qint64 secs = ms / 1000;
    const qint64 h = secs / 3600;
    const qint64 m = (secs % 3600) / 60;
    const qint64 s = secs % 60;
    if (h > 0) {
        return QStringLiteral("%1:%2:%3").arg(h).arg(m, 2, 10, QLatin1Char('0')).arg(s, 2, 10, QLatin1Char('0'));
    }
    return QStringLiteral("%1:%2").arg(m).arg(s, 2, 10, QLatin1Char('0'));
}
