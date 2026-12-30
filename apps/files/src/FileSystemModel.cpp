#include "FileSystemModel.h"

#include <QClipboard>
#include <QCoreApplication>
#include <QDateTime>
#include <QDesktopServices>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QImageReader>
#include <QProcess>
#include <QStandardPaths>
#include <QStorageInfo>
#include <QUrl>
#include <algorithm>

namespace {

QString trashFilesPath()
{
    return QDir::homePath() + QStringLiteral("/.local/share/Trash/files");
}

QString formatPermissions(QFile::Permissions perms)
{
    auto bit = [&](QFile::Permission p, QChar c) { return (perms & p) ? c : QLatin1Char('-'); };
    QString out;
    out.reserve(9);
    out += bit(QFile::ReadUser, QLatin1Char('r'));
    out += bit(QFile::WriteUser, QLatin1Char('w'));
    out += bit(QFile::ExeUser, QLatin1Char('x'));
    out += bit(QFile::ReadGroup, QLatin1Char('r'));
    out += bit(QFile::WriteGroup, QLatin1Char('w'));
    out += bit(QFile::ExeGroup, QLatin1Char('x'));
    out += bit(QFile::ReadOther, QLatin1Char('r'));
    out += bit(QFile::WriteOther, QLatin1Char('w'));
    out += bit(QFile::ExeOther, QLatin1Char('x'));
    return out;
}

} // namespace

FileSystemModel::FileSystemModel(QObject *parent)
    : QAbstractListModel(parent)
{
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, [this](const QString &) {
        loadDirectory();
    });

    buildPlaces();
    refreshDevices();
}

int FileSystemModel::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : m_visibleEntries.size();
}

QVariant FileSystemModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() < 0 || index.row() >= m_visibleEntries.size()) {
        return {};
    }
    const FileEntry &e = m_visibleEntries.at(index.row());
    switch (role) {
    case NameRole:              return e.name;
    case FilePathRole:          return e.filePath;
    case IsDirRole:             return e.isDir;
    case IsHiddenRole:          return e.isHidden;
    case IsSymlinkRole:         return e.isSymlink;
    case SizeBytesRole:         return e.sizeBytes;
    case SizeDisplayRole:       return e.sizeDisplay;
    case ModifiedTimestampRole: return e.modifiedTs;
    case ModifiedDisplayRole:   return e.modifiedDisplay;
    case MimeTypeRole:          return e.mimeType;
    case TypeLabelRole:         return e.typeLabel;
    case IconNameRole:          return e.iconName;
    case IsImageRole:           return e.isImage;
    case IsTextRole:            return e.isText;
    default:                    return {};
    }
}

QHash<int, QByteArray> FileSystemModel::roleNames() const
{
    return {
        { NameRole, "name" },
        { FilePathRole, "filePath" },
        { IsDirRole, "isDir" },
        { IsHiddenRole, "isHidden" },
        { IsSymlinkRole, "isSymlink" },
        { SizeBytesRole, "sizeBytes" },
        { SizeDisplayRole, "sizeDisplay" },
        { ModifiedTimestampRole, "modifiedTimestamp" },
        { ModifiedDisplayRole, "modifiedDisplay" },
        { MimeTypeRole, "mimeType" },
        { TypeLabelRole, "typeLabel" },
        { IconNameRole, "iconName" },
        { IsImageRole, "isImage" },
        { IsTextRole, "isText" },
    };
}

QVariantList FileSystemModel::breadcrumbs() const
{
    QVariantList list;
    if (m_currentPath.isEmpty()) {
        return list;
    }

    const QString home = QDir::cleanPath(QDir::homePath());
    const QString clean = QDir::cleanPath(m_currentPath);
    const QString trash = QDir::cleanPath(trashFilesPath());

    if (clean == trash) {
        QVariantMap seg;
        seg[QStringLiteral("name")] = QStringLiteral("Trash");
        seg[QStringLiteral("path")] = trash;
        list.append(seg);
        return list;
    }

    QString workingPath;
    QStringList parts;

    if (clean == home || clean.startsWith(home + QLatin1Char('/'))) {
        QVariantMap homeSeg;
        homeSeg[QStringLiteral("name")] = QStringLiteral("Home");
        homeSeg[QStringLiteral("path")] = home;
        list.append(homeSeg);

        workingPath = home;
        const QString rel = clean.mid(home.size());
        parts = rel.split(QLatin1Char('/'), Qt::SkipEmptyParts);
    } else {
        QVariantMap rootSeg;
        rootSeg[QStringLiteral("name")] = QStringLiteral("/");
        rootSeg[QStringLiteral("path")] = QStringLiteral("/");
        list.append(rootSeg);

        workingPath = QString();
        parts = clean.split(QLatin1Char('/'), Qt::SkipEmptyParts);
    }

    for (const QString &part : parts) {
        workingPath += QLatin1Char('/') + part;
        QVariantMap seg;
        seg[QStringLiteral("name")] = part;
        seg[QStringLiteral("path")] = workingPath;
        list.append(seg);
    }

    return list;
}

bool FileSystemModel::canGoUp() const
{
    if (m_currentPath.isEmpty()) {
        return false;
    }
    QDir dir(m_currentPath);
    return dir.cdUp();
}

void FileSystemModel::setShowHidden(bool show)
{
    if (m_showHidden == show) {
        return;
    }
    m_showHidden = show;
    emit filterChanged();
    loadDirectory();
}

void FileSystemModel::setSearchQuery(const QString &query)
{
    if (m_searchQuery == query) {
        return;
    }
    m_searchQuery = query;
    emit filterChanged();
    rebuildEntries();
}

void FileSystemModel::setSortBy(const QString &field)
{
    if (m_sortBy == field) {
        return;
    }
    m_sortBy = field;
    emit sortChanged();
    rebuildEntries();
}

void FileSystemModel::setSortAscending(bool asc)
{
    if (m_sortAscending == asc) {
        return;
    }
    m_sortAscending = asc;
    emit sortChanged();
    rebuildEntries();
}

bool FileSystemModel::isTrash() const
{
    return QDir::cleanPath(m_currentPath) == QDir::cleanPath(trashFilesPath());
}

QString FileSystemModel::clipboardSummary() const
{
    if (m_clipboardPaths.isEmpty()) {
        return {};
    }
    const QString verb = m_clipboardCut ? QStringLiteral("Cut") : QStringLiteral("Copied");
    if (m_clipboardPaths.size() == 1) {
        return QStringLiteral("%1 '%2'").arg(verb, QFileInfo(m_clipboardPaths.first()).fileName());
    }
    return QStringLiteral("%1 %2 items").arg(verb).arg(m_clipboardPaths.size());
}

bool FileSystemModel::navigateTo(const QString &rawPath, bool recordHistory)
{
    QString path = rawPath.trimmed();
    if (path.isEmpty()) {
        path = QDir::homePath();
    } else if (path == QStringLiteral("~") || path.startsWith(QStringLiteral("~/"))) {
        path = QDir::homePath() + path.mid(1);
    }

    if (QDir::cleanPath(path) == QDir::cleanPath(trashFilesPath())) {
        QDir().mkpath(trashFilesPath());
    }

    QFileInfo fi(path);
    if (!fi.exists() || !fi.isDir()) {
        emit statusToast(QStringLiteral("Folder not found: %1").arg(path), true);
        return false;
    }

    const QString clean = QDir::cleanPath(fi.absoluteFilePath());
    if (clean == m_currentPath && !m_allEntries.isEmpty()) {
        return true;
    }

    m_currentPath = clean;
    if (!m_searchQuery.isEmpty()) {
        m_searchQuery.clear();
        emit filterChanged();
    }

    if (recordHistory) {
        while (m_history.size() > m_historyIndex + 1) {
            m_history.removeLast();
        }
        if (m_history.isEmpty() || m_history.last() != clean) {
            m_history.append(clean);
            m_historyIndex = m_history.size() - 1;
        }
        emit historyChanged();
    }

    updateWatcher();
    loadDirectory();
    emit currentPathChanged();
    return true;
}

void FileSystemModel::goBack()
{
    if (!canGoBack()) {
        return;
    }
    --m_historyIndex;
    emit historyChanged();
    navigateTo(m_history.at(m_historyIndex), false);
}

void FileSystemModel::goForward()
{
    if (!canGoForward()) {
        return;
    }
    ++m_historyIndex;
    emit historyChanged();
    navigateTo(m_history.at(m_historyIndex), false);
}

void FileSystemModel::goUp()
{
    QDir dir(m_currentPath);
    if (dir.cdUp()) {
        navigateTo(dir.absolutePath(), true);
    }
}

void FileSystemModel::refresh()
{
    loadDirectory();
    refreshDevices();
}

void FileSystemModel::refreshDevices()
{
    m_devices.clear();

    const QList<QStorageInfo> volumes = QStorageInfo::mountedVolumes();
    for (const QStorageInfo &vol : volumes) {
        if (!vol.isValid() || !vol.isReady()) {
            continue;
        }
        const QString root = vol.rootPath();
        const QString fs = QString::fromLatin1(vol.fileSystemType());
        if (root != QStringLiteral("/")
            && !root.startsWith(QStringLiteral("/media"))
            && !root.startsWith(QStringLiteral("/run/media"))
            && !root.startsWith(QStringLiteral("/mnt"))) {
            continue;
        }
        if (fs == QStringLiteral("tmpfs") || fs == QStringLiteral("squashfs") || fs == QStringLiteral("overlay")) {
            continue;
        }

        const qint64 total = vol.bytesTotal();
        const qint64 avail = vol.bytesAvailable();
        const double usedRatio = (total > 0) ? qBound(0.0, double(total - avail) / double(total), 1.0) : 0.0;

        QVariantMap dev;
        dev[QStringLiteral("name")] = (root == QStringLiteral("/"))
            ? QStringLiteral("System Disk")
            : (vol.displayName().isEmpty() ? QFileInfo(root).fileName() : vol.displayName());
        dev[QStringLiteral("path")] = root;
        dev[QStringLiteral("icon")] = (root == QStringLiteral("/"))
            ? QStringLiteral("drive-harddisk")
            : QStringLiteral("drive-removable-media");
        dev[QStringLiteral("freeText")] = (total > 0)
            ? QStringLiteral("%1 free of %2").arg(formatBytes(avail), formatBytes(total))
            : root;
        dev[QStringLiteral("usedRatio")] = usedRatio;
        m_devices.append(dev);
    }

    if (m_devices.isEmpty()) {
        QVariantMap rootDev;
        rootDev[QStringLiteral("name")] = QStringLiteral("File System");
        rootDev[QStringLiteral("path")] = QStringLiteral("/");
        rootDev[QStringLiteral("icon")] = QStringLiteral("drive-harddisk");
        rootDev[QStringLiteral("freeText")] = QStringLiteral("/");
        rootDev[QStringLiteral("usedRatio")] = 0.0;
        m_devices.append(rootDev);
    }

    emit devicesChanged();
}

void FileSystemModel::openItem(const QString &filePath)
{
    QFileInfo fi(filePath);
    if (!fi.exists()) {
        emit statusToast(QStringLiteral("Item no longer exists"), true);
        return;
    }
    if (fi.isDir()) {
        navigateTo(fi.absoluteFilePath(), true);
        return;
    }

    const QString lower = fi.fileName().toLower();
    const bool isArchive = lower.endsWith(QStringLiteral(".zip"))
        || lower.endsWith(QStringLiteral(".tar"))
        || lower.endsWith(QStringLiteral(".tar.gz"))
        || lower.endsWith(QStringLiteral(".tgz"))
        || lower.endsWith(QStringLiteral(".tar.xz"))
        || lower.endsWith(QStringLiteral(".txz"))
        || lower.endsWith(QStringLiteral(".tar.bz2"))
        || lower.endsWith(QStringLiteral(".tbz2"))
        || lower.endsWith(QStringLiteral(".7z"));
    if (isArchive) {
        const QDir appDir(QCoreApplication::applicationDirPath());
        QString archiveBin = QDir::cleanPath(appDir.absoluteFilePath(QStringLiteral("../../archive/build/qwarks-archive")));
        if (!QFileInfo::exists(archiveBin) || !QFileInfo(archiveBin).isExecutable()) {
            archiveBin = QStandardPaths::findExecutable(QStringLiteral("qwarks-archive"));
        }
        if (!archiveBin.isEmpty()) {
            QProcess::startDetached(archiveBin, { fi.absoluteFilePath() });
            emit statusToast(QStringLiteral("Opened '%1' in Qwarks Archive Manager").arg(fi.fileName()));
            return;
        }
    }

    if (!QDesktopServices::openUrl(QUrl::fromLocalFile(fi.absoluteFilePath()))) {
        QProcess::startDetached(QStringLiteral("xdg-open"), { fi.absoluteFilePath() });
    }
}

void FileSystemModel::openInTerminal(const QString &dirPath)
{
    const QString target = dirPath.isEmpty() ? m_currentPath : dirPath;
    const QStringList candidates = {
        QStringLiteral("qwarks-terminal"),
        QStringLiteral("foot"),
        QStringLiteral("alacritty"),
        QStringLiteral("kitty"),
        QStringLiteral("x-terminal-emulator"),
        QStringLiteral("xterm"),
    };
    for (const QString &bin : candidates) {
        if (!QStandardPaths::findExecutable(bin).isEmpty()) {
            QProcess::startDetached(bin, {}, target);
            emit statusToast(QStringLiteral("Opened terminal in %1").arg(QFileInfo(target).fileName()));
            return;
        }
    }
    emit statusToast(QStringLiteral("No terminal emulator found"), true);
}

void FileSystemModel::copyPathToSystemClipboard(const QString &filePath)
{
    if (auto *cb = QGuiApplication::clipboard()) {
        cb->setText(filePath);
        emit statusToast(QStringLiteral("Path copied to clipboard"));
    }
}

bool FileSystemModel::createFolder(const QString &name)
{
    const QString trimmed = name.trimmed();
    if (trimmed.isEmpty() || trimmed.contains(QLatin1Char('/'))) {
        emit statusToast(QStringLiteral("Invalid folder name"), true);
        return false;
    }

    QDir dir(m_currentPath);
    if (dir.exists(trimmed)) {
        emit statusToast(QStringLiteral("'%1' already exists").arg(trimmed), true);
        return false;
    }
    if (!dir.mkdir(trimmed)) {
        emit statusToast(QStringLiteral("Could not create folder '%1'").arg(trimmed), true);
        return false;
    }

    loadDirectory();
    emit statusToast(QStringLiteral("Created folder '%1'").arg(trimmed));
    return true;
}

bool FileSystemModel::createFile(const QString &name)
{
    const QString trimmed = name.trimmed();
    if (trimmed.isEmpty() || trimmed.contains(QLatin1Char('/'))) {
        emit statusToast(QStringLiteral("Invalid file name"), true);
        return false;
    }

    const QString fullPath = QDir(m_currentPath).absoluteFilePath(trimmed);
    if (QFileInfo::exists(fullPath)) {
        emit statusToast(QStringLiteral("'%1' already exists").arg(trimmed), true);
        return false;
    }

    QFile file(fullPath);
    if (!file.open(QIODevice::WriteOnly)) {
        emit statusToast(QStringLiteral("Could not create file '%1'").arg(trimmed), true);
        return false;
    }
    file.close();
    loadDirectory();
    emit statusToast(QStringLiteral("Created '%1'").arg(trimmed));
    return true;
}

bool FileSystemModel::renameItem(const QString &oldPath, const QString &newName)
{
    const QString trimmed = newName.trimmed();
    if (trimmed.isEmpty() || trimmed.contains(QLatin1Char('/'))) {
        emit statusToast(QStringLiteral("Invalid name"), true);
        return false;
    }

    QFileInfo oldFi(oldPath);
    const QString newPath = oldFi.dir().absoluteFilePath(trimmed);
    if (oldPath == newPath) {
        return true;
    }
    if (QFileInfo::exists(newPath)) {
        emit statusToast(QStringLiteral("'%1' already exists").arg(trimmed), true);
        return false;
    }

    if (!QFile::rename(oldPath, newPath)) {
        emit statusToast(QStringLiteral("Could not rename '%1'").arg(oldFi.fileName()), true);
        return false;
    }

    loadDirectory();
    emit statusToast(QStringLiteral("Renamed to '%1'").arg(trimmed));
    return true;
}

void FileSystemModel::copyToClipboard(const QString &filePath)
{
    m_clipboardPaths = { filePath };
    m_clipboardCut = false;
    emit clipboardChanged();
    emit statusToast(QStringLiteral("Copied '%1'").arg(QFileInfo(filePath).fileName()));
}

void FileSystemModel::cutToClipboard(const QString &filePath)
{
    m_clipboardPaths = { filePath };
    m_clipboardCut = true;
    emit clipboardChanged();
    emit statusToast(QStringLiteral("Cut '%1' — navigate and press Ctrl+V").arg(QFileInfo(filePath).fileName()));
}

bool FileSystemModel::paste()
{
    if (m_clipboardPaths.isEmpty()) {
        return false;
    }

    int succeeded = 0;
    for (const QString &src : m_clipboardPaths) {
        QFileInfo srcFi(src);
        if (!srcFi.exists()) {
            continue;
        }
        const QString dst = uniqueDestination(m_currentPath, srcFi.fileName());
        if (m_clipboardCut) {
            if (QFile::rename(src, dst) || (copyPathRecursive(src, dst) && (srcFi.isDir() ? QDir(src).removeRecursively() : QFile::remove(src)))) {
                ++succeeded;
            }
        } else {
            if (copyPathRecursive(src, dst)) {
                ++succeeded;
            }
        }
    }

    const bool wasCut = m_clipboardCut;
    if (wasCut) {
        m_clipboardPaths.clear();
        m_clipboardCut = false;
        emit clipboardChanged();
    }

    loadDirectory();
    if (succeeded > 0) {
        emit statusToast(QStringLiteral("%1 %2 %3").arg(wasCut ? QStringLiteral("Moved") : QStringLiteral("Pasted")).arg(succeeded).arg(succeeded == 1 ? QStringLiteral("item") : QStringLiteral("items")));
        return true;
    }
    emit statusToast(QStringLiteral("Paste failed"), true);
    return false;
}

bool FileSystemModel::moveToTrash(const QString &filePath)
{
    QFileInfo fi(filePath);
    if (!fi.exists()) {
        return false;
    }

    if (isTrash()) {
        return deletePermanently(filePath);
    }

    if (!QFile::moveToTrash(filePath)) {
        emit statusToast(QStringLiteral("Could not move '%1' to Trash").arg(fi.fileName()), true);
        return false;
    }

    loadDirectory();
    emit statusToast(QStringLiteral("Moved '%1' to Trash").arg(fi.fileName()));
    return true;
}

bool FileSystemModel::deletePermanently(const QString &filePath)
{
    QFileInfo fi(filePath);
    if (!fi.exists()) {
        return false;
    }

    const bool ok = fi.isDir() ? QDir(filePath).removeRecursively() : QFile::remove(filePath);
    if (!ok) {
        emit statusToast(QStringLiteral("Could not delete '%1'").arg(fi.fileName()), true);
        return false;
    }

    loadDirectory();
    emit statusToast(QStringLiteral("Permanently deleted '%1'").arg(fi.fileName()));
    return true;
}

QVariantMap FileSystemModel::fileDetails(const QString &filePath) const
{
    QVariantMap info;
    QFileInfo fi(filePath);
    if (!fi.exists()) {
        return info;
    }

    const QMimeType mime = m_mimeDb.mimeTypeForFile(fi);
    info[QStringLiteral("name")] = fi.fileName();
    info[QStringLiteral("filePath")] = fi.absoluteFilePath();
    info[QStringLiteral("isDir")] = fi.isDir();
    info[QStringLiteral("mimeType")] = mime.name();
    info[QStringLiteral("typeLabel")] = resolveTypeLabel(fi, mime);
    info[QStringLiteral("iconName")] = resolveIconName(fi, mime);
    info[QStringLiteral("modified")] = fi.lastModified().toString(QStringLiteral("MMM d, yyyy · HH:mm"));
    info[QStringLiteral("permissions")] = formatPermissions(fi.permissions());
    info[QStringLiteral("owner")] = fi.owner().isEmpty() ? QStringLiteral("—") : fi.owner();
    info[QStringLiteral("symlinkTarget")] = fi.isSymLink() ? fi.symLinkTarget() : QString();

    if (fi.isDir()) {
        QDir d(fi.absoluteFilePath());
        const int count = d.entryList(QDir::AllEntries | QDir::NoDotAndDotDot).size();
        info[QStringLiteral("sizeDisplay")] = QStringLiteral("%1 %2").arg(count).arg(count == 1 ? QStringLiteral("item") : QStringLiteral("items"));
    } else {
        info[QStringLiteral("sizeDisplay")] = formatBytes(fi.size());
    }

    const bool isImg = !fi.isDir() && (mime.name().startsWith(QStringLiteral("image/"))
                                       || fi.suffix().compare(QStringLiteral("svg"), Qt::CaseInsensitive) == 0);
    info[QStringLiteral("isImage")] = isImg;
    if (isImg) {
        QImageReader reader(fi.absoluteFilePath());
        const QSize sz = reader.size();
        if (sz.isValid()) {
            info[QStringLiteral("dimensions")] = QStringLiteral("%1 × %2 px").arg(sz.width()).arg(sz.height());
        }
    }

    const bool isText = !fi.isDir() && (mime.inherits(QStringLiteral("text/plain"))
                                        || mime.name().startsWith(QStringLiteral("text/"))
                                        || mime.name().contains(QStringLiteral("json"))
                                        || mime.name().contains(QStringLiteral("xml"))
                                        || mime.name().contains(QStringLiteral("javascript")));
    info[QStringLiteral("isText")] = isText;
    return info;
}

QString FileSystemModel::readTextPreview(const QString &filePath) const
{
    QFile file(filePath);
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        return {};
    }
    const QByteArray bytes = file.read(6144);
    QString text = QString::fromUtf8(bytes);
    if (file.size() > 6144) {
        text += QStringLiteral("\n…");
    }
    return text;
}

void FileSystemModel::loadDirectory()
{
    m_allEntries.clear();

    QDir dir(m_currentPath);
    QDir::Filters filters = QDir::AllEntries | QDir::NoDotAndDotDot | QDir::System;
    if (m_showHidden) {
        filters |= QDir::Hidden;
    }

    const QFileInfoList list = dir.entryInfoList(filters);
    m_allEntries.reserve(list.size());

    const QDateTime now = QDateTime::currentDateTime();
    for (const QFileInfo &fi : list) {
        FileEntry e;
        e.name = fi.fileName();
        e.filePath = fi.absoluteFilePath();
        e.isDir = fi.isDir();
        e.isHidden = fi.isHidden() || e.name.startsWith(QLatin1Char('.'));
        e.isSymlink = fi.isSymLink();
        e.sizeBytes = e.isDir ? 0 : fi.size();
        e.modifiedTs = fi.lastModified().toSecsSinceEpoch();

        if (fi.lastModified().date() == now.date()) {
            e.modifiedDisplay = QStringLiteral("Today, ") + fi.lastModified().toString(QStringLiteral("HH:mm"));
        } else if (fi.lastModified().date().year() == now.date().year()) {
            e.modifiedDisplay = fi.lastModified().toString(QStringLiteral("MMM d, HH:mm"));
        } else {
            e.modifiedDisplay = fi.lastModified().toString(QStringLiteral("MMM d, yyyy"));
        }

        const QMimeType mime = m_mimeDb.mimeTypeForFile(fi, QMimeDatabase::MatchExtension);
        e.mimeType = mime.name();
        e.typeLabel = resolveTypeLabel(fi, mime);
        e.iconName = resolveIconName(fi, mime);

        if (e.isDir) {
            e.sizeDisplay = QStringLiteral("Folder");
        } else {
            e.sizeDisplay = formatBytes(e.sizeBytes);
        }

        e.isImage = !e.isDir && (e.mimeType.startsWith(QStringLiteral("image/"))
                                 || fi.suffix().compare(QStringLiteral("svg"), Qt::CaseInsensitive) == 0);
        e.isText = !e.isDir && (mime.inherits(QStringLiteral("text/plain"))
                                || e.mimeType.startsWith(QStringLiteral("text/"))
                                || e.mimeType.contains(QStringLiteral("json"))
                                || e.mimeType.contains(QStringLiteral("xml")));

        m_allEntries.append(e);
    }

    rebuildEntries();
}

void FileSystemModel::rebuildEntries()
{
    beginResetModel();
    m_visibleEntries.clear();

    const QString q = m_searchQuery.trimmed().toLower();
    for (const FileEntry &e : m_allEntries) {
        if (!q.isEmpty() && !e.name.toLower().contains(q) && !e.typeLabel.toLower().contains(q)) {
            continue;
        }
        m_visibleEntries.append(e);
    }

    std::sort(m_visibleEntries.begin(), m_visibleEntries.end(), [this](const FileEntry &a, const FileEntry &b) {
        if (a.isDir != b.isDir) {
            return a.isDir;
        }

        int cmp = 0;
        if (m_sortBy == QStringLiteral("size")) {
            cmp = (a.sizeBytes < b.sizeBytes) ? -1 : (a.sizeBytes > b.sizeBytes ? 1 : 0);
        } else if (m_sortBy == QStringLiteral("modified")) {
            cmp = (a.modifiedTs < b.modifiedTs) ? -1 : (a.modifiedTs > b.modifiedTs ? 1 : 0);
        } else if (m_sortBy == QStringLiteral("type")) {
            cmp = a.typeLabel.compare(b.typeLabel, Qt::CaseInsensitive);
        }

        if (cmp == 0) {
            cmp = a.name.compare(b.name, Qt::CaseInsensitive);
        }
        return m_sortAscending ? (cmp < 0) : (cmp > 0);
    });

    endResetModel();
    emit itemsChanged();
}

void FileSystemModel::buildPlaces()
{
    m_places.clear();

    auto addPlace = [this](const QString &name, const QString &path, const QString &icon, bool requireExists) {
        if (path.isEmpty()) {
            return;
        }
        if (requireExists && !QFileInfo::exists(path)) {
            return;
        }
        QVariantMap item;
        item[QStringLiteral("name")] = name;
        item[QStringLiteral("path")] = QDir::cleanPath(path);
        item[QStringLiteral("icon")] = icon;
        m_places.append(item);
    };

    const QString home = QDir::homePath();
    addPlace(QStringLiteral("Home"), home, QStringLiteral("user-home"), false);
    addPlace(QStringLiteral("Desktop"), QStandardPaths::writableLocation(QStandardPaths::DesktopLocation), QStringLiteral("user-desktop"), true);
    addPlace(QStringLiteral("Documents"), QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation), QStringLiteral("folder-documents"), true);
    addPlace(QStringLiteral("Downloads"), QStandardPaths::writableLocation(QStandardPaths::DownloadLocation), QStringLiteral("folder-download"), true);
    addPlace(QStringLiteral("Pictures"), QStandardPaths::writableLocation(QStandardPaths::PicturesLocation), QStringLiteral("folder-pictures"), true);
    addPlace(QStringLiteral("Music"), QStandardPaths::writableLocation(QStandardPaths::MusicLocation), QStringLiteral("folder-music"), true);
    addPlace(QStringLiteral("Videos"), QStandardPaths::writableLocation(QStandardPaths::MoviesLocation), QStringLiteral("folder-videos"), true);
    addPlace(QStringLiteral("Trash"), trashFilesPath(), QStringLiteral("user-trash"), false);

    emit placesChanged();
}

void FileSystemModel::updateWatcher()
{
    const QStringList watched = m_watcher.directories();
    if (!watched.isEmpty()) {
        m_watcher.removePaths(watched);
    }
    if (!m_currentPath.isEmpty() && QFileInfo::exists(m_currentPath)) {
        m_watcher.addPath(m_currentPath);
    }
}

QString FileSystemModel::formatBytes(qint64 bytes)
{
    static const char *units[] = { "B", "KB", "MB", "GB", "TB" };
    double value = double(qMax<qint64>(0, bytes));
    int unit = 0;
    while (value >= 1024.0 && unit < 4) {
        value /= 1024.0;
        ++unit;
    }
    return (unit == 0)
        ? QStringLiteral("%1 B").arg(bytes)
        : QStringLiteral("%1 %2").arg(value, 0, 'f', value < 10.0 ? 1 : 0).arg(QLatin1String(units[unit]));
}

QString FileSystemModel::resolveIconName(const QFileInfo &fi, const QMimeType &mime)
{
    if (fi.isDir()) {
        const QString name = fi.fileName().toLower();
        if (name == QStringLiteral("downloads")) return QStringLiteral("folder-download");
        if (name == QStringLiteral("documents")) return QStringLiteral("folder-documents");
        if (name == QStringLiteral("pictures") || name == QStringLiteral("images")) return QStringLiteral("folder-pictures");
        if (name == QStringLiteral("music")) return QStringLiteral("folder-music");
        if (name == QStringLiteral("videos")) return QStringLiteral("folder-videos");
        if (name == QStringLiteral("desktop")) return QStringLiteral("user-desktop");
        return QStringLiteral("folder");
    }

    if (!mime.iconName().isEmpty()) {
        return mime.iconName();
    }
    return QStringLiteral("text-x-generic");
}

QString FileSystemModel::resolveTypeLabel(const QFileInfo &fi, const QMimeType &mime)
{
    if (fi.isDir()) {
        return QStringLiteral("Folder");
    }
    const QString suffix = fi.suffix().toUpper();
    if (!suffix.isEmpty() && suffix.size() <= 6) {
        return suffix + QStringLiteral(" File");
    }
    if (!mime.comment().isEmpty()) {
        return mime.comment();
    }
    return QStringLiteral("File");
}

bool FileSystemModel::copyPathRecursive(const QString &src, const QString &dst)
{
    QFileInfo srcFi(src);
    if (!srcFi.isDir()) {
        return QFile::copy(src, dst);
    }

    QDir dstDir;
    if (!dstDir.mkpath(dst)) {
        return false;
    }

    QDir srcDir(src);
    const QFileInfoList entries = srcDir.entryInfoList(QDir::AllEntries | QDir::NoDotAndDotDot | QDir::Hidden | QDir::System);
    for (const QFileInfo &entry : entries) {
        if (!copyPathRecursive(entry.absoluteFilePath(), QDir(dst).absoluteFilePath(entry.fileName()))) {
            return false;
        }
    }
    return true;
}

QString FileSystemModel::uniqueDestination(const QString &dirPath, const QString &baseName)
{
    QDir dir(dirPath);
    QString candidate = dir.absoluteFilePath(baseName);
    if (!QFileInfo::exists(candidate)) {
        return candidate;
    }

    const QFileInfo fi(baseName);
    const QString stem = fi.completeBaseName().isEmpty() ? baseName : fi.completeBaseName();
    const QString ext = fi.suffix().isEmpty() ? QString() : (QLatin1Char('.') + fi.suffix());

    for (int i = 1; i < 1000; ++i) {
        const QString suffix = (i == 1)
            ? QStringLiteral(" (copy)")
            : QStringLiteral(" (copy %1)").arg(i);
        candidate = dir.absoluteFilePath(stem + suffix + ext);
        if (!QFileInfo::exists(candidate)) {
            return candidate;
        }
    }
    return dir.absoluteFilePath(baseName + QStringLiteral(".copy"));
}
