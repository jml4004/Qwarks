#include "CaptureBackend.h"

#include <QClipboard>
#include <QCoreApplication>
#include <QDateTime>
#include <QDesktopServices>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QImage>
#include <QPixmap>
#include <QScreen>
#include <QStandardPaths>
#include <QUrl>
#include <csignal>

CaptureBackend::CaptureBackend(QObject *parent)
    : QObject(parent)
{
    const QString pics = QStandardPaths::writableLocation(QStandardPaths::PicturesLocation);
    m_saveDirectory = (pics.isEmpty() ? QDir::homePath() + QStringLiteral("/Pictures") : pics)
                      + QStringLiteral("/Screenshots");
    QDir().mkpath(m_saveDirectory);

    m_hasGrim = !QStandardPaths::findExecutable(QStringLiteral("grim")).isEmpty();
    m_hasSlurp = !QStandardPaths::findExecutable(QStringLiteral("slurp")).isEmpty();
    m_hasWfRecorder = !QStandardPaths::findExecutable(QStringLiteral("wf-recorder")).isEmpty();

    m_countdownTimer.setInterval(1000);
    connect(&m_countdownTimer, &QTimer::timeout, this, [this]() {
        m_countdownRemaining--;
        emit countdownChanged();
        if (m_countdownRemaining <= 0) {
            m_countdownTimer.stop();
            executeCapture();
        }
    });

    m_recordTickTimer.setInterval(500);
    connect(&m_recordTickTimer, &QTimer::timeout, this, [this]() {
        const qint64 secs = m_recordClock.elapsed() / 1000;
        const qint64 mins = secs / 60;
        const qint64 rem = secs % 60;
        m_recordingElapsed = QStringLiteral("%1:%2")
                                 .arg(mins, 2, 10, QLatin1Char('0'))
                                 .arg(rem, 2, 10, QLatin1Char('0'));
        emit recordingElapsedChanged();
    });

    refreshCaptures();
    setStatus(QStringLiteral("Ready · Saves to %1").arg(m_saveDirectory));
}

CaptureBackend::~CaptureBackend()
{
    if (m_recordProc && m_recordProc->state() != QProcess::NotRunning) {
        const qint64 pid = m_recordProc->processId();
        if (pid > 0) {
            ::kill(static_cast<pid_t>(pid), SIGINT);
        }
        if (!m_recordProc->waitForFinished(1500)) {
            m_recordProc->terminate();
            if (!m_recordProc->waitForFinished(800)) {
                m_recordProc->kill();
            }
        }
    }
    if (m_captureProc && m_captureProc->state() != QProcess::NotRunning) {
        m_captureProc->kill();
        m_captureProc->waitForFinished(500);
    }
}

void CaptureBackend::setCaptureMode(int mode)
{
    const int clamped = qBound(0, mode, 2);
    if (m_captureMode == clamped)
        return;
    m_captureMode = clamped;
    emit captureModeChanged();
}

void CaptureBackend::setDelaySeconds(int sec)
{
    const int clamped = qBound(0, sec, 30);
    if (m_delaySeconds == clamped)
        return;
    m_delaySeconds = clamped;
    emit delaySecondsChanged();
}

void CaptureBackend::setIncludeAudio(bool v)
{
    if (m_includeAudio == v)
        return;
    m_includeAudio = v;
    emit includeAudioChanged();
}

void CaptureBackend::setSelectedIndex(int idx)
{
    if (m_recentCaptures.isEmpty()) {
        if (m_selectedIndex != -1) {
            m_selectedIndex = -1;
            emit selectedIndexChanged();
        }
        return;
    }
    const int clamped = qBound(0, idx, m_recentCaptures.size() - 1);
    if (m_selectedIndex == clamped)
        return;
    m_selectedIndex = clamped;
    emit selectedIndexChanged();
}

QVariantMap CaptureBackend::selectedCapture() const
{
    if (m_selectedIndex >= 0 && m_selectedIndex < m_recentCaptures.size()) {
        return m_recentCaptures.at(m_selectedIndex).toMap();
    }
    return {};
}

void CaptureBackend::captureNow()
{
    if (m_recording) {
        stopRecording();
        return;
    }
    if (m_countdownRemaining > 0) {
        cancelCountdown();
        return;
    }
    if (m_delaySeconds > 0) {
        m_countdownRemaining = m_delaySeconds;
        emit countdownChanged();
        setStatus(QStringLiteral("Capturing in %1s...").arg(m_countdownRemaining));
        m_countdownTimer.start();
    } else {
        executeCapture();
    }
}

void CaptureBackend::cancelCountdown()
{
    m_countdownTimer.stop();
    if (m_countdownRemaining != 0) {
        m_countdownRemaining = 0;
        emit countdownChanged();
    }
    setStatus(QStringLiteral("Capture cancelled"));
}

void CaptureBackend::executeCapture()
{
    QDir().mkpath(m_saveDirectory);
    const QString stamp = QDateTime::currentDateTime().toString(QStringLiteral("yyyy-MM-dd_HH-mm-ss"));

    if (m_captureMode == 0) {
        takeFullscreenScreenshot(m_saveDirectory + QStringLiteral("/Screenshot_") + stamp + QStringLiteral(".png"));
    } else if (m_captureMode == 1) {
        takeRegionScreenshot(m_saveDirectory + QStringLiteral("/Region_") + stamp + QStringLiteral(".png"));
    } else {
        startScreenRecording(m_saveDirectory + QStringLiteral("/Recording_") + stamp + QStringLiteral(".mp4"));
    }
}

void CaptureBackend::takeFullscreenScreenshot(const QString &outPath)
{
    if (m_hasGrim) {
        if (m_captureProc) {
            m_captureProc->deleteLater();
        }
        m_captureProc = new QProcess(this);
        connect(m_captureProc, qOverload<int, QProcess::ExitStatus>(&QProcess::finished),
                this, [this, outPath](int code, QProcess::ExitStatus) {
                    if (code == 0 && QFileInfo::exists(outPath)) {
                        refreshCaptures();
                        copyImageToClipboard(outPath);
                        setStatus(QStringLiteral("Saved & copied: %1").arg(QFileInfo(outPath).fileName()));
                    } else {
                        const QString err = QString::fromUtf8(m_captureProc->readAllStandardError()).trimmed();
                        setStatus(err.isEmpty() ? QStringLiteral("grim capture failed (Wayland compositor required)") : err);
                    }
                });
        setStatus(QStringLiteral("Taking fullscreen screenshot..."));
        m_captureProc->start(QStringLiteral("grim"), {outPath});
        return;
    }

    // Fallback: Qt screen grab (works on X11/XWayland or embedded preview)
    QScreen *screen = QGuiApplication::primaryScreen();
    if (screen) {
        const QPixmap pm = screen->grabWindow(0);
        if (!pm.isNull() && pm.save(outPath, "PNG")) {
            refreshCaptures();
            copyImageToClipboard(outPath);
            setStatus(QStringLiteral("Saved & copied: %1").arg(QFileInfo(outPath).fileName()));
            return;
        }
    }
    setStatus(QStringLiteral("Install 'grim' for Wayland screenshots (sudo apt install grim slurp)"));
}

void CaptureBackend::takeRegionScreenshot(const QString &outPath)
{
    if (!m_hasGrim || !m_hasSlurp) {
        setStatus(QStringLiteral("Region capture requires 'grim' and 'slurp' (sudo apt install grim slurp)"));
        return;
    }

    if (m_captureProc) {
        m_captureProc->deleteLater();
    }
    m_captureProc = new QProcess(this);
    connect(m_captureProc, qOverload<int, QProcess::ExitStatus>(&QProcess::finished),
            this, [this, outPath](int code, QProcess::ExitStatus) {
                if (code != 0) {
                    setStatus(QStringLiteral("Region selection cancelled"));
                    return;
                }
                const QString geom = QString::fromUtf8(m_captureProc->readAllStandardOutput()).trimmed();
                if (geom.isEmpty()) {
                    setStatus(QStringLiteral("No region selected"));
                    return;
                }
                auto *grimProc = new QProcess(this);
                connect(grimProc, qOverload<int, QProcess::ExitStatus>(&QProcess::finished),
                        this, [this, grimProc, outPath](int gCode, QProcess::ExitStatus) {
                            if (gCode == 0 && QFileInfo::exists(outPath)) {
                                refreshCaptures();
                                copyImageToClipboard(outPath);
                                setStatus(QStringLiteral("Region saved & copied: %1").arg(QFileInfo(outPath).fileName()));
                            } else {
                                setStatus(QStringLiteral("grim region capture failed"));
                            }
                            grimProc->deleteLater();
                        });
                grimProc->start(QStringLiteral("grim"), {QStringLiteral("-g"), geom, outPath});
            });
    setStatus(QStringLiteral("Drag on screen to select a region..."));
    m_captureProc->start(QStringLiteral("slurp"), {});
}

void CaptureBackend::startScreenRecording(const QString &outPath)
{
    if (!m_hasWfRecorder) {
        setStatus(QStringLiteral("Screen recording requires 'wf-recorder' (sudo apt install wf-recorder)"));
        return;
    }

    if (m_recordProc) {
        m_recordProc->deleteLater();
    }
    m_recordProc = new QProcess(this);
    m_currentRecordingPath = outPath;

    connect(m_recordProc, qOverload<int, QProcess::ExitStatus>(&QProcess::finished),
            this, [this](int code, QProcess::ExitStatus) {
                m_recordTickTimer.stop();
                m_recording = false;
                emit recordingChanged();
                refreshCaptures();
                if (QFileInfo::exists(m_currentRecordingPath) && QFileInfo(m_currentRecordingPath).size() > 0) {
                    setStatus(QStringLiteral("Recording saved: %1").arg(QFileInfo(m_currentRecordingPath).fileName()));
                } else {
                    const QString err = QString::fromUtf8(m_recordProc->readAllStandardError()).trimmed();
                    setStatus(err.isEmpty() ? QStringLiteral("Recording stopped (exit %1)").arg(code) : err);
                }
            });

    QStringList args = {QStringLiteral("-f"), outPath};
    if (m_includeAudio) {
        args << QStringLiteral("-a");
    }

    m_recordingElapsed = QStringLiteral("00:00");
    emit recordingElapsedChanged();
    m_recordClock.start();
    m_recordTickTimer.start();
    m_recording = true;
    emit recordingChanged();
    setStatus(QStringLiteral("Recording screen..."));
    m_recordProc->start(QStringLiteral("wf-recorder"), args);
}

void CaptureBackend::stopRecording()
{
    if (!m_recording || !m_recordProc)
        return;

    const qint64 pid = m_recordProc->processId();
    if (pid > 0) {
        ::kill(static_cast<pid_t>(pid), SIGINT);
    } else {
        m_recordProc->terminate();
    }
    setStatus(QStringLiteral("Finalizing recording..."));
}

void CaptureBackend::refreshCaptures()
{
    QVariantList list;
    QDir dir(m_saveDirectory);
    const QStringList filters = {
        QStringLiteral("*.png"), QStringLiteral("*.jpg"), QStringLiteral("*.jpeg"),
        QStringLiteral("*.webp"), QStringLiteral("*.mp4"), QStringLiteral("*.mkv"),
        QStringLiteral("*.webm")
    };
    const QFileInfoList entries = dir.entryInfoList(filters, QDir::Files, QDir::Time);

    for (const QFileInfo &fi : entries) {
        const QString ext = fi.suffix().toLower();
        const bool isVideo = (ext == QLatin1String("mp4") || ext == QLatin1String("mkv") || ext == QLatin1String("webm"));
        QVariantMap item;
        item.insert(QStringLiteral("name"), fi.fileName());
        item.insert(QStringLiteral("path"), fi.absoluteFilePath());
        item.insert(QStringLiteral("url"), QUrl::fromLocalFile(fi.absoluteFilePath()).toString());
        item.insert(QStringLiteral("isVideo"), isVideo);
        item.insert(QStringLiteral("sizeText"), formatSize(fi.size()));
        item.insert(QStringLiteral("modifiedText"), fi.lastModified().toString(QStringLiteral("MMM d, hh:mm")));
        list.append(item);
    }

    m_recentCaptures = list;
    emit recentCapturesChanged();

    if (m_recentCaptures.isEmpty()) {
        m_selectedIndex = -1;
    } else {
        m_selectedIndex = qBound(0, m_selectedIndex < 0 ? 0 : m_selectedIndex, m_recentCaptures.size() - 1);
    }
    emit selectedIndexChanged();
}

void CaptureBackend::copyImageToClipboard(const QString &path)
{
    QImage img(path);
    if (img.isNull()) {
        setStatus(QStringLiteral("Cannot copy non-image file to clipboard"));
        return;
    }
    if (QClipboard *cb = QGuiApplication::clipboard()) {
        cb->setImage(img);
        setStatus(QStringLiteral("Copied %1 to clipboard").arg(QFileInfo(path).fileName()));
    }
}

void CaptureBackend::openInPhotos(const QString &path)
{
    const QString bin = findSiblingApp(QStringLiteral("qwarks-photos"));
    if (!bin.isEmpty()) {
        QProcess::startDetached(bin, {path});
        setStatus(QStringLiteral("Opened in Qwarks Photos"));
        return;
    }
    QDesktopServices::openUrl(QUrl::fromLocalFile(path));
}

void CaptureBackend::openInVideos(const QString &path)
{
    const QString bin = findSiblingApp(QStringLiteral("qwarks-videos"));
    if (!bin.isEmpty()) {
        QProcess::startDetached(bin, {path});
        setStatus(QStringLiteral("Opened in Qwarks Videos"));
        return;
    }
    QDesktopServices::openUrl(QUrl::fromLocalFile(path));
}

void CaptureBackend::openSaveFolder()
{
    const QString bin = findSiblingApp(QStringLiteral("qwarks-files"));
    if (!bin.isEmpty()) {
        QProcess::startDetached(bin, {m_saveDirectory});
        return;
    }
    QDesktopServices::openUrl(QUrl::fromLocalFile(m_saveDirectory));
}

void CaptureBackend::deleteCapture(const QString &path)
{
    if (QFile::remove(path)) {
        setStatus(QStringLiteral("Deleted %1").arg(QFileInfo(path).fileName()));
        refreshCaptures();
    } else {
        setStatus(QStringLiteral("Failed to delete file"));
    }
}

void CaptureBackend::setStatus(const QString &text)
{
    if (m_statusText == text)
        return;
    m_statusText = text;
    emit statusTextChanged();
}

QString CaptureBackend::findSiblingApp(const QString &binaryName) const
{
    // Map binary name "qwarks-photos" -> sibling "../photos/build/qwarks-photos"
    const QString shortName = binaryName.startsWith(QStringLiteral("qwarks-"))
                                  ? binaryName.mid(7)
                                  : binaryName;
    const QDir appDir(QCoreApplication::applicationDirPath());
    const QString devCandidate = QDir::cleanPath(
        appDir.absoluteFilePath(QStringLiteral("../../%1/build/%2").arg(shortName, binaryName)));
    if (QFileInfo::exists(devCandidate) && QFileInfo(devCandidate).isExecutable()) {
        return devCandidate;
    }
    return QStandardPaths::findExecutable(binaryName);
}

QString CaptureBackend::formatSize(qint64 bytes)
{
    if (bytes < 1024)
        return QStringLiteral("%1 B").arg(bytes);
    if (bytes < 1024 * 1024)
        return QStringLiteral("%1 KB").arg(bytes / 1024.0, 0, 'f', 1);
    return QStringLiteral("%1 MB").arg(bytes / (1024.0 * 1024.0), 0, 'f', 2);
}
