#pragma once

#include <QObject>
#include <QProcess>
#include <QString>
#include <QTimer>
#include <QVariantList>
#include <QElapsedTimer>

class CaptureBackend : public QObject
{
    Q_OBJECT
    Q_PROPERTY(int captureMode READ captureMode WRITE setCaptureMode NOTIFY captureModeChanged)
    Q_PROPERTY(int delaySeconds READ delaySeconds WRITE setDelaySeconds NOTIFY delaySecondsChanged)
    Q_PROPERTY(bool includeAudio READ includeAudio WRITE setIncludeAudio NOTIFY includeAudioChanged)
    Q_PROPERTY(int countdownRemaining READ countdownRemaining NOTIFY countdownChanged)
    Q_PROPERTY(bool recording READ recording NOTIFY recordingChanged)
    Q_PROPERTY(QString recordingElapsed READ recordingElapsed NOTIFY recordingElapsedChanged)
    Q_PROPERTY(QString saveDirectory READ saveDirectory NOTIFY saveDirectoryChanged)
    Q_PROPERTY(QVariantList recentCaptures READ recentCaptures NOTIFY recentCapturesChanged)
    Q_PROPERTY(int selectedIndex READ selectedIndex WRITE setSelectedIndex NOTIFY selectedIndexChanged)
    Q_PROPERTY(QVariantMap selectedCapture READ selectedCapture NOTIFY selectedIndexChanged)
    Q_PROPERTY(QString statusText READ statusText NOTIFY statusTextChanged)
    Q_PROPERTY(bool hasGrim READ hasGrim CONSTANT)
    Q_PROPERTY(bool hasSlurp READ hasSlurp CONSTANT)
    Q_PROPERTY(bool hasWfRecorder READ hasWfRecorder CONSTANT)

public:
    explicit CaptureBackend(QObject *parent = nullptr);
    ~CaptureBackend() override;

    int captureMode() const { return m_captureMode; }
    void setCaptureMode(int mode);

    int delaySeconds() const { return m_delaySeconds; }
    void setDelaySeconds(int sec);

    bool includeAudio() const { return m_includeAudio; }
    void setIncludeAudio(bool v);

    int countdownRemaining() const { return m_countdownRemaining; }
    bool recording() const { return m_recording; }
    QString recordingElapsed() const { return m_recordingElapsed; }
    QString saveDirectory() const { return m_saveDirectory; }
    QVariantList recentCaptures() const { return m_recentCaptures; }

    int selectedIndex() const { return m_selectedIndex; }
    void setSelectedIndex(int idx);
    QVariantMap selectedCapture() const;

    QString statusText() const { return m_statusText; }
    bool hasGrim() const { return m_hasGrim; }
    bool hasSlurp() const { return m_hasSlurp; }
    bool hasWfRecorder() const { return m_hasWfRecorder; }

    Q_INVOKABLE void captureNow();
    Q_INVOKABLE void cancelCountdown();
    Q_INVOKABLE void stopRecording();
    Q_INVOKABLE void refreshCaptures();
    Q_INVOKABLE void copyImageToClipboard(const QString &path);
    Q_INVOKABLE void openInPhotos(const QString &path);
    Q_INVOKABLE void openInVideos(const QString &path);
    Q_INVOKABLE void openSaveFolder();
    Q_INVOKABLE void deleteCapture(const QString &path);

signals:
    void captureModeChanged();
    void delaySecondsChanged();
    void includeAudioChanged();
    void countdownChanged();
    void recordingChanged();
    void recordingElapsedChanged();
    void saveDirectoryChanged();
    void recentCapturesChanged();
    void selectedIndexChanged();
    void statusTextChanged();

private:
    void executeCapture();
    void takeFullscreenScreenshot(const QString &outPath);
    void takeRegionScreenshot(const QString &outPath);
    void startScreenRecording(const QString &outPath);
    void setStatus(const QString &text);
    QString findSiblingApp(const QString &binaryName) const;
    static QString formatSize(qint64 bytes);

    int m_captureMode = 0; // 0 = Fullscreen, 1 = Region, 2 = Screen Record
    int m_delaySeconds = 0;
    bool m_includeAudio = false;
    int m_countdownRemaining = 0;
    bool m_recording = false;
    QString m_recordingElapsed = QStringLiteral("00:00");
    QString m_saveDirectory;
    QString m_currentRecordingPath;
    QVariantList m_recentCaptures;
    int m_selectedIndex = -1;
    QString m_statusText;

    bool m_hasGrim = false;
    bool m_hasSlurp = false;
    bool m_hasWfRecorder = false;

    QTimer m_countdownTimer;
    QTimer m_recordTickTimer;
    QElapsedTimer m_recordClock;
    QProcess *m_recordProc = nullptr;
    QProcess *m_captureProc = nullptr;
};
