#include "EditorBackend.h"
#include "CodeSyntaxHighlighter.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QFontDatabase>
#include <QSaveFile>
#include <QStandardPaths>
#include <QTextDocument>
#include <QVariantMap>
#include <algorithm>

namespace {

QString pickMonoFont()
{
    const QStringList preferred = {
        QStringLiteral("JetBrains Mono"),
        QStringLiteral("Fira Code"),
        QStringLiteral("DejaVu Sans Mono"),
        QStringLiteral("Liberation Mono"),
        QStringLiteral("Noto Sans Mono"),
    };
    const QStringList families = QFontDatabase::families();
    for (const QString &f : preferred) {
        if (families.contains(f, Qt::CaseInsensitive)) {
            return f;
        }
    }
    return QFontDatabase::systemFont(QFontDatabase::FixedFont).family();
}

} // namespace

EditorBackend::EditorBackend(const QStringList &initialFiles, QObject *parent)
    : QObject(parent)
    , m_initialFiles(initialFiles)
    , m_defaultMonoFont(pickMonoFont())
{
}

QStringList EditorBackend::languages() const
{
    return {
        QStringLiteral("Plain Text"),
        QStringLiteral("C++"),
        QStringLiteral("QML"),
        QStringLiteral("JavaScript"),
        QStringLiteral("Python"),
        QStringLiteral("Shell"),
        QStringLiteral("Config"),
        QStringLiteral("JSON"),
        QStringLiteral("CMake"),
        QStringLiteral("Markdown"),
    };
}

QString EditorBackend::urlToLocalFile(const QUrl &url) const
{
    return url.isLocalFile() ? url.toLocalFile() : url.toString();
}

QUrl EditorBackend::localFileToUrl(const QString &path) const
{
    return QUrl::fromLocalFile(path);
}

QString EditorBackend::fileName(const QString &path) const
{
    if (path.isEmpty()) {
        return QStringLiteral("Untitled");
    }
    return QFileInfo(path).fileName();
}

QString EditorBackend::parentDir(const QString &path) const
{
    if (path.isEmpty()) {
        return QDir::currentPath();
    }
    QFileInfo fi(path);
    if (fi.isDir()) {
        QDir d(fi.absoluteFilePath());
        if (d.cdUp()) {
            return d.absolutePath();
        }
        return fi.absoluteFilePath();
    }
    return fi.absolutePath();
}

QString EditorBackend::joinPath(const QString &dirPath, const QString &name) const
{
    return QDir(dirPath).absoluteFilePath(name.trimmed());
}

QString EditorBackend::homeDir() const
{
    return QDir::homePath();
}

QString EditorBackend::currentWorkingDir() const
{
    return QDir::currentPath();
}

QVariantList EditorBackend::quickPlaces() const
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

    add(QStringLiteral("Current Folder"), QDir::currentPath(), true);
    add(QStringLiteral("Home"), QDir::homePath(), false);
    add(QStringLiteral("Desktop"), QStandardPaths::writableLocation(QStandardPaths::DesktopLocation), true);
    add(QStringLiteral("Documents"), QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation), true);
    add(QStringLiteral("Downloads"), QStandardPaths::writableLocation(QStandardPaths::DownloadLocation), true);
    return list;
}

QVariantList EditorBackend::listDirectory(const QString &dirPath, bool showHidden) const
{
    QVariantList result;
    QDir dir(dirPath.isEmpty() ? QDir::homePath() : dirPath);
    if (!dir.exists()) {
        return result;
    }

    QDir::Filters filters = QDir::AllEntries | QDir::NoDotAndDotDot;
    if (showHidden) {
        filters |= QDir::Hidden;
    }
    QFileInfoList entries = dir.entryInfoList(filters);
    std::sort(entries.begin(), entries.end(), [](const QFileInfo &a, const QFileInfo &b) {
        if (a.isDir() != b.isDir()) return a.isDir();
        return a.fileName().compare(b.fileName(), Qt::CaseInsensitive) < 0;
    });

    auto fmtSize = [](qint64 bytes) {
        if (bytes < 1024) return QStringLiteral("%1 B").arg(bytes);
        if (bytes < 1024 * 1024) return QStringLiteral("%1 KB").arg(bytes / 1024.0, 0, 'f', 1);
        return QStringLiteral("%1 MB").arg(bytes / (1024.0 * 1024.0), 0, 'f', 1);
    };

    for (const QFileInfo &fi : entries) {
        QVariantMap row;
        row[QStringLiteral("name")] = fi.fileName();
        row[QStringLiteral("filePath")] = fi.absoluteFilePath();
        row[QStringLiteral("isDir")] = fi.isDir();
        row[QStringLiteral("sizeDisplay")] = fi.isDir() ? QStringLiteral("Folder") : fmtSize(fi.size());
        result.append(row);
    }
    return result;
}

bool EditorBackend::createFolder(const QString &dirPath, const QString &name)
{
    m_lastError.clear();
    const QString trimmed = name.trimmed();
    if (trimmed.isEmpty() || trimmed.contains(QLatin1Char('/'))) {
        m_lastError = QStringLiteral("Invalid folder name");
        return false;
    }
    QDir d(dirPath);
    if (!d.mkdir(trimmed)) {
        m_lastError = QStringLiteral("Could not create folder");
        return false;
    }
    return true;
}

QString EditorBackend::readFile(const QString &path)
{
    m_lastError.clear();
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        m_lastError = file.errorString();
        return {};
    }
    return QString::fromUtf8(file.readAll());
}

bool EditorBackend::writeFile(const QString &path, const QString &content)
{
    m_lastError.clear();
    QSaveFile file(path);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Text)) {
        m_lastError = file.errorString();
        return false;
    }
    const QByteArray bytes = content.toUtf8();
    if (file.write(bytes) != bytes.size()) {
        m_lastError = file.errorString();
        file.cancelWriting();
        return false;
    }
    if (!file.commit()) {
        m_lastError = file.errorString();
        return false;
    }
    return true;
}

QString EditorBackend::detectLanguage(const QString &path) const
{
    if (path.isEmpty()) {
        return QStringLiteral("Plain Text");
    }
    const QFileInfo fi(path);
    const QString name = fi.fileName();
    const QString ext = fi.suffix().toLower();

    if (name == QStringLiteral("CMakeLists.txt") || ext == QStringLiteral("cmake")) {
        return QStringLiteral("CMake");
    }
    if (name == QStringLiteral("Makefile") || ext == QStringLiteral("sh") || ext == QStringLiteral("bash") || ext == QStringLiteral("zsh")) {
        return QStringLiteral("Shell");
    }
    if (ext == QStringLiteral("cpp") || ext == QStringLiteral("cc") || ext == QStringLiteral("cxx")
        || ext == QStringLiteral("c") || ext == QStringLiteral("h") || ext == QStringLiteral("hpp")) {
        return QStringLiteral("C++");
    }
    if (ext == QStringLiteral("qml")) {
        return QStringLiteral("QML");
    }
    if (ext == QStringLiteral("js") || ext == QStringLiteral("mjs") || ext == QStringLiteral("ts")) {
        return QStringLiteral("JavaScript");
    }
    if (ext == QStringLiteral("py")) {
        return QStringLiteral("Python");
    }
    if (ext == QStringLiteral("json")) {
        return QStringLiteral("JSON");
    }
    if (ext == QStringLiteral("md") || ext == QStringLiteral("markdown")) {
        return QStringLiteral("Markdown");
    }
    if (ext == QStringLiteral("conf") || ext == QStringLiteral("ini") || ext == QStringLiteral("cfg")
        || ext == QStringLiteral("desktop") || ext == QStringLiteral("service") || ext == QStringLiteral("yml")
        || ext == QStringLiteral("yaml") || ext == QStringLiteral("toml") || ext == QStringLiteral("desc")) {
        return QStringLiteral("Config");
    }
    return QStringLiteral("Plain Text");
}

void EditorBackend::configureHighlighter(QQuickTextDocument *quickDoc,
                                         const QString &language,
                                         bool darkMode)
{
    if (!quickDoc) {
        return;
    }
    QTextDocument *doc = quickDoc->textDocument();
    if (!doc) {
        return;
    }

    auto *hl = m_highlighters.value(doc, nullptr);
    if (!hl) {
        hl = new CodeSyntaxHighlighter(doc);
        m_highlighters.insert(doc, hl);
        connect(doc, &QObject::destroyed, this, [this, doc]() {
            m_highlighters.remove(doc);
        });
    }
    hl->configure(language, darkMode);
}

QVariantList EditorBackend::findMatches(const QString &text,
                                        const QString &query,
                                        bool caseSensitive) const
{
    QVariantList out;
    if (query.isEmpty() || text.isEmpty()) {
        return out;
    }
    const Qt::CaseSensitivity cs = caseSensitive ? Qt::CaseSensitive : Qt::CaseInsensitive;
    int pos = 0;
    while ((pos = text.indexOf(query, pos, cs)) >= 0) {
        out.append(pos);
        pos += query.length();
        if (out.size() >= 2000) {
            break;
        }
    }
    return out;
}
