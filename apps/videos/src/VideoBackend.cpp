#include "VideoBackend.h"

#include <QDateTime>
#include <QDir>
#include <QFileInfo>
#include <QStandardPaths>
#include <QUrl>
#include <QVariantMap>
#include <algorithm>

VideoBackend::VideoBackend(const QStringList &initialFiles, QObject *parent)
    : QObject(parent)
    , m_initialFiles(initialFiles)
{
    auto addSample = [this](const QString &title, const QString &subtitle, const QString &url) {
        QVariantMap m;
        m[QStringLiteral("title")] = title;
        m[QStringLiteral("subtitle")] = subtitle;
        m[QStringLiteral("url")] = url;
        m_sampleStreams.append(m);
    };

    // Open-license Blender Foundation HD sample streams for instant playback testing
    addSample(QStringLiteral("Big Buck Bunny (720p)"),
              QStringLiteral("Blender Foundation · MP4 Stream"),
              QStringLiteral("https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4"));
    addSample(QStringLiteral("Sintel (HD)"),
              QStringLiteral("Blender Foundation · Open Movie"),
              QStringLiteral("https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/Sintel.mp4"));
    addSample(QStringLiteral("Tears of Steel (HD)"),
              QStringLiteral("Blender Foundation · Sci-Fi Short"),
              QStringLiteral("https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/TearsOfSteel.mp4"));
}

bool VideoBackend::isVideoFile(const QString &suffix)
{
    static const QStringList exts = {
        QStringLiteral("mp4"), QStringLiteral("mkv"), QStringLiteral("webm"),
        QStringLiteral("mov"), QStringLiteral("avi"), QStringLiteral("m4v"),
        QStringLiteral("flv"), QStringLiteral("ogv"), QStringLiteral("ts"),
        QStringLiteral("m2ts"), QStringLiteral("mpeg"), QStringLiteral("mpg"),
        QStringLiteral("wmv"), QStringLiteral("3gp")
    };
    return exts.contains(suffix.toLower());
}

QString VideoBackend::homeDir() const
{
    return QDir::homePath();
}

QString VideoBackend::videosDir() const
{
    const QString v = QStandardPaths::writableLocation(QStandardPaths::MoviesLocation);
    return QFileInfo::exists(v) ? v : QDir::homePath();
}

QString VideoBackend::picturesDir() const
{
    const QString p = QStandardPaths::writableLocation(QStandardPaths::PicturesLocation);
    return QFileInfo::exists(p) ? p : QDir::homePath();
}

QString VideoBackend::parentDir(const QString &dirPath) const
{
    QDir d(dirPath.isEmpty() ? QDir::homePath() : dirPath);
    if (d.cdUp()) return d.absolutePath();
    return d.absolutePath();
}

QString VideoBackend::fileName(const QString &pathOrUrl) const
{
    if (pathOrUrl.isEmpty()) return QStringLiteral("No Video");
    if (pathOrUrl.startsWith(QStringLiteral("http://")) || pathOrUrl.startsWith(QStringLiteral("https://"))) {
        const QUrl u(pathOrUrl);
        const QString fn = u.fileName();
        return fn.isEmpty() ? u.host() : fn;
    }
    return QFileInfo(pathOrUrl).fileName();
}

QString VideoBackend::toMediaUrl(const QString &pathOrUrl) const
{
    const QString s = pathOrUrl.trimmed();
    if (s.startsWith(QStringLiteral("http://")) || s.startsWith(QStringLiteral("https://")) || s.startsWith(QStringLiteral("file://"))) {
        return s;
    }
    return QUrl::fromLocalFile(QFileInfo(s).absoluteFilePath()).toString();
}

QString VideoBackend::nextScreenshotPath() const
{
    const QString dir = picturesDir();
    QDir().mkpath(dir);
    const QString stamp = QDateTime::currentDateTime().toString(QStringLiteral("yyyyMMdd-HHmmss"));
    return QDir(dir).absoluteFilePath(QStringLiteral("Qwarks-Video-%1.png").arg(stamp));
}

QVariantList VideoBackend::quickPlaces() const
{
    QVariantList list;
    auto add = [&](const QString &label, const QString &path, bool requireExists) {
        if (path.isEmpty()) return;
        if (requireExists && !QFileInfo::exists(path)) return;
        const QString clean = QDir::cleanPath(path);
        for (const QVariant &v : list) {
            if (v.toMap().value(QStringLiteral("path")).toString() == clean) return;
        }
        QVariantMap item;
        item[QStringLiteral("name")] = label;
        item[QStringLiteral("path")] = clean;
        list.append(item);
    };

    add(QStringLiteral("Videos"), QStandardPaths::writableLocation(QStandardPaths::MoviesLocation), true);
    add(QStringLiteral("Downloads"), QStandardPaths::writableLocation(QStandardPaths::DownloadLocation), true);
    add(QStringLiteral("Home"), QDir::homePath(), false);
    add(QStringLiteral("Current Folder"), QDir::currentPath(), true);
    return list;
}

QVariantList VideoBackend::listDirectory(const QString &dirPath, bool showHidden) const
{
    QVariantList result;
    QDir dir(dirPath.isEmpty() ? QDir::homePath() : dirPath);
    if (!dir.exists()) return result;

    QDir::Filters filters = QDir::AllEntries | QDir::NoDotAndDotDot;
    if (showHidden) filters |= QDir::Hidden;

    QFileInfoList entries = dir.entryInfoList(filters);
    std::sort(entries.begin(), entries.end(), [](const QFileInfo &a, const QFileInfo &b) {
        if (a.isDir() != b.isDir()) return a.isDir();
        return a.fileName().compare(b.fileName(), Qt::CaseInsensitive) < 0;
    });

    auto fmtSize = [](qint64 bytes) {
        if (bytes < 1024 * 1024) return QStringLiteral("%1 KB").arg(qMax<qint64>(1, bytes / 1024));
        if (bytes < 1024LL * 1024 * 1024) return QStringLiteral("%1 MB").arg(bytes / (1024.0 * 1024.0), 0, 'f', 1);
        return QStringLiteral("%1 GB").arg(bytes / (1024.0 * 1024.0 * 1024.0), 0, 'f', 2);
    };

    for (const QFileInfo &fi : entries) {
        if (!fi.isDir() && !isVideoFile(fi.suffix())) {
            continue;
        }
        QVariantMap row;
        row[QStringLiteral("name")] = fi.fileName();
        row[QStringLiteral("filePath")] = fi.absoluteFilePath();
        row[QStringLiteral("isDir")] = fi.isDir();
        row[QStringLiteral("format")] = fi.isDir() ? QString() : fi.suffix().toUpper();
        row[QStringLiteral("sizeDisplay")] = fi.isDir() ? QStringLiteral("Folder") : fmtSize(fi.size());
        result.append(row);
    }
    return result;
}

QVariantList VideoBackend::siblingVideos(const QString &filePath) const
{
    QVariantList list;
    QFileInfo fi(filePath);
    if (!fi.exists()) return list;

    QDir dir = fi.dir();
    const QFileInfoList files = dir.entryInfoList(QDir::Files, QDir::Name | QDir::IgnoreCase);
    for (const QFileInfo &f : files) {
        if (!isVideoFile(f.suffix())) continue;
        QVariantMap m;
        m[QStringLiteral("title")] = f.fileName();
        m[QStringLiteral("url")] = QUrl::fromLocalFile(f.absoluteFilePath()).toString();
        m[QStringLiteral("subtitle")] = f.suffix().toUpper() + QStringLiteral(" · Local Video");
        list.append(m);
    }
    return list;
}
