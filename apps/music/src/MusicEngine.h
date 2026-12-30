#pragma once

#include <QAudioOutput>
#include <QMediaPlayer>
#include <QNetworkAccessManager>
#include <QObject>
#include <QString>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>

class MusicEngine : public QObject
{
    Q_OBJECT

    // Playback state
    Q_PROPERTY(bool playing READ playing NOTIFY playbackChanged)
    Q_PROPERTY(bool buffering READ buffering NOTIFY playbackChanged)
    Q_PROPERTY(bool isLiveStream READ isLiveStream NOTIFY currentTrackChanged)
    Q_PROPERTY(qint64 positionMs READ positionMs NOTIFY positionChanged)
    Q_PROPERTY(qint64 durationMs READ durationMs NOTIFY durationChanged)
    Q_PROPERTY(QString positionText READ positionText NOTIFY positionChanged)
    Q_PROPERTY(QString durationText READ durationText NOTIFY durationChanged)
    Q_PROPERTY(int volume READ volume WRITE setVolume NOTIFY volumeChanged)
    Q_PROPERTY(bool muted READ muted WRITE setMuted NOTIFY volumeChanged)
    Q_PROPERTY(bool shuffle READ shuffle WRITE setShuffle NOTIFY playbackModeChanged)
    Q_PROPERTY(QString repeatMode READ repeatMode WRITE setRepeatMode NOTIFY playbackModeChanged)
    Q_PROPERTY(QVariantMap currentTrack READ currentTrack NOTIFY currentTrackChanged)
    Q_PROPERTY(QVariantList queue READ queue NOTIFY queueChanged)
    Q_PROPERTY(int queueIndex READ queueIndex NOTIFY queueChanged)

    // Local library
    Q_PROPERTY(QVariantList localTracks READ localTracks NOTIFY localLibraryChanged)
    Q_PROPERTY(QStringList libraryFolders READ libraryFolders NOTIFY localLibraryChanged)

    // Internet Radio
    Q_PROPERTY(QVariantList curatedStations READ curatedStations CONSTANT)
    Q_PROPERTY(QVariantList favoriteStations READ favoriteStations NOTIFY radioFavoritesChanged)
    Q_PROPERTY(QVariantList radioSearchResults READ radioSearchResults NOTIFY radioSearchChanged)
    Q_PROPERTY(bool radioSearching READ radioSearching NOTIFY radioSearchChanged)

public:
    explicit MusicEngine(QObject *parent = nullptr);

    bool playing() const;
    bool buffering() const { return m_buffering; }
    bool isLiveStream() const { return m_currentTrack.value(QStringLiteral("isLive")).toBool(); }
    qint64 positionMs() const { return m_player.position(); }
    qint64 durationMs() const { return m_player.duration(); }
    QString positionText() const;
    QString durationText() const;

    int volume() const { return m_volume; }
    void setVolume(int vol);
    bool muted() const { return m_muted; }
    void setMuted(bool m);
    bool shuffle() const { return m_shuffle; }
    void setShuffle(bool s);
    QString repeatMode() const { return m_repeatMode; }
    void setRepeatMode(const QString &mode);

    QVariantMap currentTrack() const { return m_currentTrack; }
    QVariantList queue() const { return m_queue; }
    int queueIndex() const { return m_queueIndex; }

    QVariantList localTracks() const { return m_localTracks; }
    QStringList libraryFolders() const { return m_libraryFolders; }

    QVariantList curatedStations() const { return m_curatedStations; }
    QVariantList favoriteStations() const { return m_favoriteStations; }
    QVariantList radioSearchResults() const { return m_radioSearchResults; }
    bool radioSearching() const { return m_radioSearching; }

    // Playback actions
    Q_INVOKABLE void playTrackList(const QVariantList &tracks, int startIndex = 0);
    Q_INVOKABLE void playSingle(const QVariantMap &track);
    Q_INVOKABLE void enqueueTrack(const QVariantMap &track);
    Q_INVOKABLE void playQueueIndex(int index);
    Q_INVOKABLE void removeFromQueue(int index);
    Q_INVOKABLE void clearQueue();
    Q_INVOKABLE void togglePlayPause();
    Q_INVOKABLE void stop();
    Q_INVOKABLE void next();
    Q_INVOKABLE void previous();
    Q_INVOKABLE void seek(qint64 ms);
    Q_INVOKABLE void cycleRepeatMode();

    // Local library actions
    Q_INVOKABLE void rescanLocalLibrary();
    Q_INVOKABLE void addLibraryFolder(const QString &dirPath);
    Q_INVOKABLE void removeLibraryFolder(const QString &dirPath);

    // Safe folder browser helpers (for adding music folders without portal dialogs)
    Q_INVOKABLE QString homeDir() const;
    Q_INVOKABLE QString musicDir() const;
    Q_INVOKABLE QString parentDir(const QString &dirPath) const;
    Q_INVOKABLE QVariantList quickPlaces() const;
    Q_INVOKABLE QVariantList listSubdirectories(const QString &dirPath) const;

    // Internet Radio actions
    Q_INVOKABLE void searchRadioBrowser(const QString &query);
    Q_INVOKABLE void addCustomStation(const QString &name, const QString &url, const QString &genre = QString());
    Q_INVOKABLE void toggleFavoriteStation(const QVariantMap &station);
    Q_INVOKABLE bool isFavoriteStation(const QString &streamUrl) const;

signals:
    void playbackChanged();
    void positionChanged();
    void durationChanged();
    void volumeChanged();
    void playbackModeChanged();
    void currentTrackChanged();
    void queueChanged();
    void localLibraryChanged();
    void radioFavoritesChanged();
    void radioSearchChanged();
    void statusToast(const QString &message, bool isError = false);

private:
    void startIndex(int index);
    void loadSettings();
    void saveLibraryFolders();
    void saveFavoriteStations();
    void initCuratedStations();
    static QString formatMs(qint64 ms);

    QMediaPlayer m_player;
    QAudioOutput m_audioOut;
    QNetworkAccessManager m_nam;

    bool m_buffering = false;
    int m_volume = 78;
    bool m_muted = false;
    bool m_shuffle = false;
    QString m_repeatMode = QStringLiteral("off"); // "off" | "all" | "one"

    QVariantMap m_currentTrack;
    QVariantList m_queue;
    int m_queueIndex = -1;

    QStringList m_libraryFolders;
    QVariantList m_localTracks;

    QVariantList m_curatedStations;
    QVariantList m_favoriteStations;
    QVariantList m_radioSearchResults;
    bool m_radioSearching = false;
};
