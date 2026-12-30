#include "NotesBackend.h"

#include <QCoreApplication>
#include <QDateTime>
#include <QDesktopServices>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QProcess>
#include <QRegularExpression>
#include <QSettings>
#include <QStandardPaths>
#include <QTextStream>
#include <QUrl>
#include <algorithm>

NotesBackend::NotesBackend(QObject *parent)
    : QObject(parent)
{
    const QString docs = QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation);
    m_rootDirectory = (docs.isEmpty() ? QDir::homePath() + QStringLiteral("/Documents") : docs)
                      + QStringLiteral("/QwarksNotes");

    m_autoSaveTimer.setSingleShot(true);
    m_autoSaveTimer.setInterval(350);
    connect(&m_autoSaveTimer, &QTimer::timeout, this, &NotesBackend::flushSave);

    ensureDefaultStructure();
    loadPinnedSet();
    scanAll();

    if (!m_notes.isEmpty()) {
        selectNote(m_notes.first().toMap().value(QStringLiteral("path")).toString());
    }
}

NotesBackend::~NotesBackend()
{
    flushSave();
}

void NotesBackend::ensureDefaultStructure()
{
    QDir root(m_rootDirectory);
    root.mkpath(QStringLiteral("Personal"));
    root.mkpath(QStringLiteral("Work"));
    root.mkpath(QStringLiteral("Ideas"));

    // Seed welcome note only if no markdown files exist yet
    bool hasAny = false;
    const QStringList subdirs = root.entryList(QDir::Dirs | QDir::NoDotAndDotDot);
    for (const QString &sub : subdirs) {
        if (!QDir(root.filePath(sub)).entryList({QStringLiteral("*.md")}, QDir::Files).isEmpty()) {
            hasAny = true;
            break;
        }
    }
    if (!hasAny) {
        const QString welcomePath = root.filePath(QStringLiteral("Personal/Welcome to Qwarks Notes.md"));
        QFile f(welcomePath);
        if (f.open(QIODevice::WriteOnly | QIODevice::Text)) {
            QTextStream out(&f);
            out << "# Welcome to Qwarks Notes\n\n"
                << "All your notes are saved as clean **Markdown** (`.md`) files inside `~/Documents/QwarksNotes`.\n\n"
                << "## Highlights\n"
                << "- **Write, Split, or Preview** Markdown side by side\n"
                << "- Organize with **Folders**, **Pinned Notes**, and instant search\n"
                << "- Automatic saving as you type\n\n"
                << "## Quick Checklist\n"
                << "- [x] Set up Qwarks desktop apps\n"
                << "- [ ] Try Split view using the toolbar above\n"
                << "- [ ] Create your first note with `+ New Note`\n";
            f.close();
        }
    }
}

void NotesBackend::loadPinnedSet()
{
    QSettings s(QStringLiteral("Qwarks"), QStringLiteral("Notes"));
    const QStringList list = s.value(QStringLiteral("PinnedNotes")).toStringList();
    m_pinnedRelPaths = QSet<QString>(list.begin(), list.end());
}

void NotesBackend::savePinnedSet()
{
    QSettings s(QStringLiteral("Qwarks"), QStringLiteral("Notes"));
    s.setValue(QStringLiteral("PinnedNotes"), QStringList(m_pinnedRelPaths.begin(), m_pinnedRelPaths.end()));
}

void NotesBackend::scanAll()
{
    m_allNotes.clear();
    QDir root(m_rootDirectory);
    const QStringList dirNames = root.entryList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name);

    QHash<QString, int> folderCounts;
    int pinnedTotal = 0;

    for (const QString &folder : dirNames) {
        QDir sub(root.filePath(folder));
        const QFileInfoList files = sub.entryInfoList({QStringLiteral("*.md")}, QDir::Files, QDir::Time);
        folderCounts[folder] = files.size();

        for (const QFileInfo &fi : files) {
            NoteRecord rec;
            rec.path = fi.absoluteFilePath();
            rec.relPath = folder + QLatin1Char('/') + fi.fileName();
            rec.folder = folder;
            rec.title = fi.completeBaseName();
            rec.modifiedMs = fi.lastModified().toMSecsSinceEpoch();
            rec.modifiedText = fi.lastModified().toString(QStringLiteral("MMM d, hh:mm"));
            rec.pinned = m_pinnedRelPaths.contains(rec.relPath);
            if (rec.pinned) {
                pinnedTotal++;
            }

            QFile f(rec.path);
            if (f.open(QIODevice::ReadOnly | QIODevice::Text)) {
                const QString body = QString::fromUtf8(f.read(512));
                rec.excerpt = extractExcerpt(body);
            }
            m_allNotes.append(rec);
        }
    }

    // Sort: pinned first, then most recently modified
    std::sort(m_allNotes.begin(), m_allNotes.end(), [](const NoteRecord &a, const NoteRecord &b) {
        if (a.pinned != b.pinned)
            return a.pinned > b.pinned;
        return a.modifiedMs > b.modifiedMs;
    });

    QVariantList folderList;
    auto addFolderEntry = [&](const QString &name, int count, bool isVirtual) {
        QVariantMap m;
        m.insert(QStringLiteral("name"), name);
        m.insert(QStringLiteral("count"), count);
        m.insert(QStringLiteral("isVirtual"), isVirtual);
        folderList.append(m);
    };
    addFolderEntry(QStringLiteral("All Notes"), m_allNotes.size(), true);
    addFolderEntry(QStringLiteral("Pinned"), pinnedTotal, true);
    for (const QString &folder : dirNames) {
        addFolderEntry(folder, folderCounts.value(folder, 0), false);
    }

    m_folders = folderList;
    emit foldersChanged();
    rebuildVisibleNotes();
}

void NotesBackend::rebuildVisibleNotes()
{
    const QString q = m_searchQuery.trimmed().toLower();
    QVariantList list;

    for (const NoteRecord &rec : m_allNotes) {
        if (m_selectedFolder == QLatin1String("Pinned") && !rec.pinned)
            continue;
        if (m_selectedFolder != QLatin1String("All Notes")
            && m_selectedFolder != QLatin1String("Pinned")
            && rec.folder != m_selectedFolder) {
            continue;
        }
        if (!q.isEmpty()) {
            if (!rec.title.toLower().contains(q) && !rec.excerpt.toLower().contains(q)
                && !rec.folder.toLower().contains(q)) {
                continue;
            }
        }

        QVariantMap m;
        m.insert(QStringLiteral("path"), rec.path);
        m.insert(QStringLiteral("relPath"), rec.relPath);
        m.insert(QStringLiteral("folder"), rec.folder);
        m.insert(QStringLiteral("title"), rec.title);
        m.insert(QStringLiteral("excerpt"), rec.excerpt);
        m.insert(QStringLiteral("modifiedText"), rec.modifiedText);
        m.insert(QStringLiteral("pinned"), rec.pinned);
        list.append(m);
    }

    m_notes = list;
    emit notesChanged();
}

void NotesBackend::selectFolder(const QString &folder)
{
    if (m_selectedFolder == folder)
        return;
    flushSave();
    m_selectedFolder = folder;
    emit selectedFolderChanged();
    rebuildVisibleNotes();
}

void NotesBackend::setSearchQuery(const QString &query)
{
    if (m_searchQuery == query)
        return;
    m_searchQuery = query;
    emit searchQueryChanged();
    rebuildVisibleNotes();
}

void NotesBackend::createFolder(const QString &name)
{
    const QString clean = sanitizeName(name);
    if (clean.isEmpty() || clean == QLatin1String("All Notes") || clean == QLatin1String("Pinned"))
        return;
    QDir(m_rootDirectory).mkpath(clean);
    scanAll();
    selectFolder(clean);
}

void NotesBackend::selectNote(const QString &path)
{
    if (path.isEmpty() || path == m_selectedNotePath)
        return;
    flushSave();

    QFileInfo fi(path);
    if (!fi.exists())
        return;

    QFile f(path);
    QString content;
    if (f.open(QIODevice::ReadOnly | QIODevice::Text)) {
        content = QString::fromUtf8(f.readAll());
    }

    m_selectedNotePath = fi.absoluteFilePath();
    m_currentFolder = fi.dir().dirName();
    m_selectedRelPath = m_currentFolder + QLatin1Char('/') + fi.fileName();
    m_currentTitle = fi.completeBaseName();
    m_currentContent = content;
    m_currentPinned = m_pinnedRelPaths.contains(m_selectedRelPath);
    m_dirty = false;

    updateWordStats(content);
    setSaveStatus(QStringLiteral("Saved"));
    emit currentNoteChanged();
}

void NotesBackend::createNote()
{
    flushSave();
    QString folder = m_selectedFolder;
    if (folder == QLatin1String("All Notes") || folder == QLatin1String("Pinned") || folder.isEmpty()) {
        folder = QStringLiteral("Personal");
    }
    QDir dir(m_rootDirectory + QLatin1Char('/') + folder);
    dir.mkpath(QStringLiteral("."));

    QString base = QStringLiteral("Untitled Note");
    QString candidate = dir.filePath(base + QStringLiteral(".md"));
    int n = 2;
    while (QFileInfo::exists(candidate)) {
        candidate = dir.filePath(QStringLiteral("%1 %2.md").arg(base).arg(n++));
    }

    QFile f(candidate);
    if (f.open(QIODevice::WriteOnly | QIODevice::Text)) {
        const QString title = QFileInfo(candidate).completeBaseName();
        f.write(QStringLiteral("# %1\n\n").arg(title).toUtf8());
        f.close();
    }

    scanAll();
    selectNote(candidate);
}

void NotesBackend::renameCurrentNote(const QString &newTitle)
{
    if (m_selectedNotePath.isEmpty())
        return;
    flushSave();

    const QString clean = sanitizeName(newTitle);
    if (clean.isEmpty() || clean == m_currentTitle)
        return;

    QFileInfo oldFi(m_selectedNotePath);
    const QString newPath = oldFi.dir().filePath(clean + QStringLiteral(".md"));
    if (QFileInfo::exists(newPath)) {
        setSaveStatus(QStringLiteral("A note with that name already exists"));
        return;
    }

    if (QFile::rename(m_selectedNotePath, newPath)) {
        const QString oldRel = m_selectedRelPath;
        const QString newRel = m_currentFolder + QLatin1Char('/') + clean + QStringLiteral(".md");
        if (m_pinnedRelPaths.remove(oldRel)) {
            m_pinnedRelPaths.insert(newRel);
            savePinnedSet();
        }
        m_selectedNotePath = newPath;
        m_selectedRelPath = newRel;
        m_currentTitle = clean;
        scanAll();
        emit currentNoteChanged();
        setSaveStatus(QStringLiteral("Renamed & saved"));
    }
}

void NotesBackend::updateContent(const QString &content)
{
    if (m_selectedNotePath.isEmpty() || content == m_currentContent)
        return;
    m_currentContent = content;
    m_dirty = true;
    updateWordStats(content);
    setSaveStatus(QStringLiteral("Saving..."));
    m_autoSaveTimer.start();
}

void NotesBackend::flushSave()
{
    if (!m_dirty || m_selectedNotePath.isEmpty())
        return;
    m_autoSaveTimer.stop();

    QFile f(m_selectedNotePath);
    if (f.open(QIODevice::WriteOnly | QIODevice::Text | QIODevice::Truncate)) {
        f.write(m_currentContent.toUtf8());
        f.close();
        m_dirty = false;
        setSaveStatus(QStringLiteral("Saved"));
        scanAll();
    } else {
        setSaveStatus(QStringLiteral("Failed to save"));
    }
}

void NotesBackend::togglePin(const QString &relPath)
{
    if (relPath.isEmpty())
        return;
    if (m_pinnedRelPaths.contains(relPath)) {
        m_pinnedRelPaths.remove(relPath);
    } else {
        m_pinnedRelPaths.insert(relPath);
    }
    savePinnedSet();
    if (relPath == m_selectedRelPath) {
        m_currentPinned = m_pinnedRelPaths.contains(relPath);
        emit currentNoteChanged();
    }
    scanAll();
}

void NotesBackend::deleteNote(const QString &path)
{
    if (path.isEmpty())
        return;
    if (path == m_selectedNotePath) {
        m_autoSaveTimer.stop();
        m_dirty = false;
    }

    QFileInfo fi(path);
    const QString rel = fi.dir().dirName() + QLatin1Char('/') + fi.fileName();
    if (QFile::remove(path)) {
        if (m_pinnedRelPaths.remove(rel)) {
            savePinnedSet();
        }
        if (path == m_selectedNotePath) {
            m_selectedNotePath.clear();
            m_selectedRelPath.clear();
            m_currentTitle.clear();
            m_currentContent.clear();
            m_currentFolder.clear();
            m_currentPinned = false;
            updateWordStats(QString());
            emit currentNoteChanged();
        }
        scanAll();
        if (m_selectedNotePath.isEmpty() && !m_notes.isEmpty()) {
            selectNote(m_notes.first().toMap().value(QStringLiteral("path")).toString());
        }
    }
}

void NotesBackend::openNotesFolder()
{
    const QDir appDir(QCoreApplication::applicationDirPath());
    const QString devFiles = QDir::cleanPath(appDir.absoluteFilePath(QStringLiteral("../../files/build/qwarks-files")));
    if (QFileInfo::exists(devFiles) && QFileInfo(devFiles).isExecutable()) {
        QProcess::startDetached(devFiles, {m_rootDirectory});
        return;
    }
    const QString sysFiles = QStandardPaths::findExecutable(QStringLiteral("qwarks-files"));
    if (!sysFiles.isEmpty()) {
        QProcess::startDetached(sysFiles, {m_rootDirectory});
        return;
    }
    QDesktopServices::openUrl(QUrl::fromLocalFile(m_rootDirectory));
}

void NotesBackend::updateWordStats(const QString &text)
{
    m_charCount = text.size();
    static const QRegularExpression wordRe(QStringLiteral("\\S+"));
    int words = 0;
    auto it = wordRe.globalMatch(text);
    while (it.hasNext()) {
        it.next();
        words++;
    }
    m_wordCount = words;
    emit statsChanged();
}

void NotesBackend::setSaveStatus(const QString &status)
{
    if (m_saveStatus == status)
        return;
    m_saveStatus = status;
    emit saveStatusChanged();
}

QString NotesBackend::sanitizeName(const QString &raw)
{
    QString out = raw.trimmed();
    out.remove(QRegularExpression(QStringLiteral("[/\\\\:*?\"<>|]")));
    return out.trimmed();
}

QString NotesBackend::extractExcerpt(const QString &content)
{
    const QStringList lines = content.split(QLatin1Char('\n'));
    QStringList parts;
    for (QString line : lines) {
        line = line.trimmed();
        if (line.isEmpty())
            continue;
        while (line.startsWith(QLatin1Char('#'))) {
            line.remove(0, 1);
            line = line.trimmed();
        }
        parts.append(line);
        if (parts.join(QLatin1Char(' ')).size() > 90)
            break;
    }
    QString excerpt = parts.join(QStringLiteral(" · "));
    if (excerpt.size() > 96) {
        excerpt = excerpt.left(93) + QStringLiteral("...");
    }
    return excerpt.isEmpty() ? QStringLiteral("Empty note") : excerpt;
}
