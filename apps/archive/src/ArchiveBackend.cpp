#include "ArchiveBackend.h"

#include <QCoreApplication>
#include <QDateTime>
#include <QDesktopServices>
#include <QDir>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QStandardPaths>
#include <QUrl>

namespace {

const char *kListScript = R"PY(
import sys, os, json, zipfile, tarfile, datetime

path = sys.argv[1]
low = path.lower()
entries = []

if low.endswith(".zip"):
    with zipfile.ZipFile(path, "r") as zf:
        for info in zf.infolist():
            dt = ""
            try:
                dt = datetime.datetime(*info.date_time).strftime("%Y-%m-%d %H:%M")
            except Exception:
                pass
            entries.append({
                "name": info.filename,
                "size": info.file_size,
                "compressed": info.compress_size,
                "isDir": info.is_dir(),
                "modified": dt
            })
elif any(low.endswith(ext) for ext in (".tar", ".tar.gz", ".tgz", ".tar.xz", ".txz", ".tar.bz2", ".tbz2")):
    with tarfile.open(path, "r:*") as tf:
        for m in tf.getmembers():
            dt = ""
            try:
                dt = datetime.datetime.fromtimestamp(m.mtime).strftime("%Y-%m-%d %H:%M")
            except Exception:
                pass
            entries.append({
                "name": m.name + ("/" if m.isdir() and not m.name.endswith("/") else ""),
                "size": m.size,
                "compressed": m.size,
                "isDir": m.isdir(),
                "modified": dt
            })
else:
    sys.stderr.write("Unsupported archive format")
    sys.exit(2)

print(json.dumps(entries))
)PY";

const char *kExtractScript = R"PY(
import sys, os, zipfile, tarfile

archive_path = sys.argv[1]
dest_dir = os.path.abspath(sys.argv[2])
os.makedirs(dest_dir, exist_ok=True)
low = archive_path.lower()

def safe_join(base, member):
    target = os.path.abspath(os.path.join(base, member))
    if not (target == base or target.startswith(base + os.sep)):
        raise ValueError("Unsafe path in archive: " + member)
    return target

if low.endswith(".zip"):
    with zipfile.ZipFile(archive_path, "r") as zf:
        for info in zf.infolist():
            safe_join(dest_dir, info.filename)
        zf.extractall(dest_dir)
elif any(low.endswith(ext) for ext in (".tar", ".tar.gz", ".tgz", ".tar.xz", ".txz", ".tar.bz2", ".tbz2")):
    with tarfile.open(archive_path, "r:*") as tf:
        for m in tf.getmembers():
            safe_join(dest_dir, m.name)
        tf.extractall(dest_dir)
else:
    sys.stderr.write("Unsupported archive format")
    sys.exit(2)

print("OK")
)PY";

const char *kCreateScript = R"PY(
import sys, os, zipfile, tarfile

out_path = sys.argv[1]
fmt = sys.argv[2]
inputs = sys.argv[3:]

if fmt == "zip":
    with zipfile.ZipFile(out_path, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        for src in inputs:
            src = os.path.abspath(src)
            base_name = os.path.basename(src.rstrip(os.sep))
            if os.path.isdir(src):
                for root, dirs, files in os.walk(src):
                    rel_root = os.path.relpath(root, os.path.dirname(src))
                    if not dirs and not files:
                        zf.writestr(rel_root.rstrip("/") + "/", "")
                    for fn in files:
                        full = os.path.join(root, fn)
                        arc = os.path.relpath(full, os.path.dirname(src))
                        zf.write(full, arc)
            elif os.path.isfile(src):
                zf.write(src, base_name)
elif fmt in ("tar.gz", "tar.xz"):
    mode = "w:gz" if fmt == "tar.gz" else "w:xz"
    with tarfile.open(out_path, mode) as tf:
        for src in inputs:
            src = os.path.abspath(src)
            tf.add(src, arcname=os.path.basename(src.rstrip(os.sep)))
else:
    sys.stderr.write("Unsupported output format: " + fmt)
    sys.exit(2)

print("OK")
)PY";

} // namespace

ArchiveBackend::ArchiveBackend(QObject *parent)
    : QObject(parent)
{
    browseHome();
}

ArchiveBackend::~ArchiveBackend()
{
    if (m_proc && m_proc->state() != QProcess::NotRunning) {
        m_proc->kill();
        m_proc->waitForFinished(500);
    }
}

void ArchiveBackend::setSearchQuery(const QString &query)
{
    if (m_searchQuery == query)
        return;
    m_searchQuery = query;
    emit searchQueryChanged();
    applyFilter();
}

void ArchiveBackend::openArchive(const QString &path)
{
    if (m_busy || path.isEmpty())
        return;

    QFileInfo fi(path);
    if (!fi.exists() || !fi.isFile()) {
        setStatus(QStringLiteral("Archive not found: %1").arg(path));
        return;
    }

    const QString fmt = detectFormat(path);
    m_archivePath = fi.absoluteFilePath();
    m_archiveName = fi.fileName();
    m_archiveFormat = fmt;
    m_archiveSizeText = formatSize(fi.size());
    emit archiveChanged();

    if (fmt == QLatin1String("7Z")) {
        QString sevenZ = QStandardPaths::findExecutable(QStringLiteral("7z"));
        if (sevenZ.isEmpty()) sevenZ = QStandardPaths::findExecutable(QStringLiteral("7za"));
        if (sevenZ.isEmpty()) {
            setStatus(QStringLiteral("Install p7zip-full to inspect .7z archives"));
            return;
        }
        setBusy(true);
        setStatus(QStringLiteral("Reading %1...").arg(m_archiveName));
        runWorker(sevenZ, {QStringLiteral("l"), QStringLiteral("-slt"), m_archivePath},
                  [this](int code, const QByteArray &out, const QByteArray &err) {
                      setBusy(false);
                      if (code != 0) {
                          setStatus(QStringLiteral("Failed to inspect 7z: %1").arg(QString::fromUtf8(err).trimmed()));
                          return;
                      }
                      QVariantList list;
                      qint64 totalBytes = 0;
                      QVariantMap cur;
                      const QStringList lines = QString::fromUtf8(out).split(QLatin1Char('\n'));
                      bool inItems = false;
                      auto flushCur = [&]() {
                          if (!cur.contains(QStringLiteral("name"))) return;
                          const qint64 sz = cur.value(QStringLiteral("size")).toLongLong();
                          const qint64 comp = cur.value(QStringLiteral("compressed")).toLongLong();
                          totalBytes += sz;
                          cur.insert(QStringLiteral("sizeText"), cur.value(QStringLiteral("isDir")).toBool() ? QStringLiteral("—") : formatSize(sz));
                          cur.insert(QStringLiteral("compressedText"), cur.value(QStringLiteral("isDir")).toBool() ? QStringLiteral("—") : formatSize(comp));
                          list.append(cur);
                          cur.clear();
                      };
                      for (const QString &raw : lines) {
                          const QString line = raw.trimmed();
                          if (line == QLatin1String("----------")) {
                              inItems = true;
                              continue;
                          }
                          if (!inItems) continue;
                          if (line.isEmpty()) {
                              flushCur();
                          } else if (line.startsWith(QLatin1String("Path = "))) {
                              cur.insert(QStringLiteral("name"), line.mid(7));
                          } else if (line.startsWith(QLatin1String("Size = "))) {
                              cur.insert(QStringLiteral("size"), line.mid(7).toLongLong());
                          } else if (line.startsWith(QLatin1String("Packed Size = "))) {
                              cur.insert(QStringLiteral("compressed"), line.mid(14).toLongLong());
                          } else if (line.startsWith(QLatin1String("Folder = "))) {
                              cur.insert(QStringLiteral("isDir"), line.mid(9) == QLatin1String("+"));
                          } else if (line.startsWith(QLatin1String("Modified = "))) {
                              cur.insert(QStringLiteral("modifiedText"), line.mid(11).left(16));
                          }
                      }
                      flushCur();
                      m_allEntries = list;
                      m_totalUncompressedText = formatSize(totalBytes);
                      emit archiveChanged();
                      applyFilter();
                      setStatus(QStringLiteral("Loaded %1 entries from %2").arg(m_allEntries.size()).arg(m_archiveName));
                  });
        return;
    }

    setBusy(true);
    setStatus(QStringLiteral("Inspecting %1...").arg(m_archiveName));
    runWorker(QStringLiteral("python3"), {QStringLiteral("-c"), QString::fromUtf8(kListScript), m_archivePath},
              [this](int code, const QByteArray &out, const QByteArray &err) {
                  setBusy(false);
                  if (code != 0) {
                      setStatus(QStringLiteral("Error reading archive: %1").arg(QString::fromUtf8(err).trimmed()));
                      return;
                  }
                  const QJsonDocument doc = QJsonDocument::fromJson(out);
                  QVariantList list;
                  qint64 totalBytes = 0;
                  for (const QJsonValue &v : doc.array()) {
                      const QJsonObject obj = v.toObject();
                      const bool isDir = obj.value(QStringLiteral("isDir")).toBool();
                      const qint64 sz = static_cast<qint64>(obj.value(QStringLiteral("size")).toDouble());
                      const qint64 comp = static_cast<qint64>(obj.value(QStringLiteral("compressed")).toDouble());
                      if (!isDir) totalBytes += sz;
                      QVariantMap m;
                      m.insert(QStringLiteral("name"), obj.value(QStringLiteral("name")).toString());
                      m.insert(QStringLiteral("size"), sz);
                      m.insert(QStringLiteral("sizeText"), isDir ? QStringLiteral("—") : formatSize(sz));
                      m.insert(QStringLiteral("compressed"), comp);
                      m.insert(QStringLiteral("compressedText"), isDir ? QStringLiteral("—") : formatSize(comp));
                      m.insert(QStringLiteral("isDir"), isDir);
                      m.insert(QStringLiteral("modifiedText"), obj.value(QStringLiteral("modified")).toString());
                      list.append(m);
                  }
                  m_allEntries = list;
                  m_totalUncompressedText = formatSize(totalBytes);
                  emit archiveChanged();
                  applyFilter();
                  setStatus(QStringLiteral("Loaded %1 entries (%2 uncompressed)").arg(m_allEntries.size()).arg(m_totalUncompressedText));
              });
}

void ArchiveBackend::extractAll(const QString &destDir)
{
    if (m_busy || m_archivePath.isEmpty() || destDir.isEmpty())
        return;

    setBusy(true);
    setStatus(QStringLiteral("Extracting %1 to %2...").arg(m_archiveName, destDir));

    if (m_archiveFormat == QLatin1String("7Z")) {
        QString sevenZ = QStandardPaths::findExecutable(QStringLiteral("7z"));
        if (sevenZ.isEmpty()) sevenZ = QStandardPaths::findExecutable(QStringLiteral("7za"));
        if (sevenZ.isEmpty()) {
            setBusy(false);
            setStatus(QStringLiteral("Install p7zip-full to extract .7z archives"));
            return;
        }
        runWorker(sevenZ, {QStringLiteral("x"), QStringLiteral("-y"), QStringLiteral("-o") + destDir, m_archivePath},
                  [this, destDir](int code, const QByteArray &, const QByteArray &err) {
                      setBusy(false);
                      if (code == 0) {
                          m_lastExtractedDir = destDir;
                          emit lastExtractedDirChanged();
                          setStatus(QStringLiteral("Extracted cleanly to %1").arg(destDir));
                      } else {
                          setStatus(QStringLiteral("Extraction failed: %1").arg(QString::fromUtf8(err).trimmed()));
                      }
                  });
        return;
    }

    runWorker(QStringLiteral("python3"), {QStringLiteral("-c"), QString::fromUtf8(kExtractScript), m_archivePath, destDir},
              [this, destDir](int code, const QByteArray &, const QByteArray &err) {
                  setBusy(false);
                  if (code == 0) {
                      m_lastExtractedDir = destDir;
                      emit lastExtractedDirChanged();
                      setStatus(QStringLiteral("Extracted cleanly to %1").arg(destDir));
                  } else {
                      setStatus(QStringLiteral("Extraction failed: %1").arg(QString::fromUtf8(err).trimmed()));
                  }
              });
}

void ArchiveBackend::addStagedPath(const QString &path)
{
    QFileInfo fi(path);
    if (!fi.exists())
        return;
    const QString abs = fi.absoluteFilePath();
    for (const QVariant &v : m_stagedPaths) {
        if (v.toMap().value(QStringLiteral("path")).toString() == abs)
            return;
    }
    QVariantMap m;
    m.insert(QStringLiteral("name"), fi.fileName());
    m.insert(QStringLiteral("path"), abs);
    m.insert(QStringLiteral("isDir"), fi.isDir());
    m_stagedPaths.append(m);
    emit stagedPathsChanged();
}

void ArchiveBackend::removeStagedPath(int index)
{
    if (index < 0 || index >= m_stagedPaths.size())
        return;
    m_stagedPaths.removeAt(index);
    emit stagedPathsChanged();
}

void ArchiveBackend::clearStagedPaths()
{
    m_stagedPaths.clear();
    emit stagedPathsChanged();
}

void ArchiveBackend::createArchive(const QString &outputDir, const QString &fileName, const QString &format)
{
    if (m_busy || m_stagedPaths.isEmpty())
        return;

    QString cleanName = fileName.trimmed();
    if (cleanName.isEmpty()) {
        cleanName = QStringLiteral("qwarks-archive");
    }
    const QString suffix = QLatin1Char('.') + format;
    if (!cleanName.endsWith(suffix, Qt::CaseInsensitive)) {
        cleanName += suffix;
    }

    const QString dir = outputDir.isEmpty() ? QDir::homePath() : outputDir;
    QDir().mkpath(dir);
    const QString outPath = QDir(dir).filePath(cleanName);

    QStringList args = {QStringLiteral("-c"), QString::fromUtf8(kCreateScript), outPath, format};
    for (const QVariant &v : m_stagedPaths) {
        args << v.toMap().value(QStringLiteral("path")).toString();
    }

    setBusy(true);
    setStatus(QStringLiteral("Creating %1...").arg(cleanName));
    runWorker(QStringLiteral("python3"), args,
              [this, outPath](int code, const QByteArray &, const QByteArray &err) {
                  setBusy(false);
                  if (code == 0 && QFileInfo::exists(outPath)) {
                      setStatus(QStringLiteral("Created %1").arg(QFileInfo(outPath).fileName()));
                      openArchive(outPath);
                  } else {
                      setStatus(QStringLiteral("Create failed: %1").arg(QString::fromUtf8(err).trimmed()));
                  }
              });
}

void ArchiveBackend::openFolderInFiles(const QString &dirPath)
{
    if (dirPath.isEmpty())
        return;
    const QDir appDir(QCoreApplication::applicationDirPath());
    const QString devFiles = QDir::cleanPath(appDir.absoluteFilePath(QStringLiteral("../../files/build/qwarks-files")));
    if (QFileInfo::exists(devFiles) && QFileInfo(devFiles).isExecutable()) {
        QProcess::startDetached(devFiles, {dirPath});
        return;
    }
    const QString sysFiles = QStandardPaths::findExecutable(QStringLiteral("qwarks-files"));
    if (!sysFiles.isEmpty()) {
        QProcess::startDetached(sysFiles, {dirPath});
        return;
    }
    QDesktopServices::openUrl(QUrl::fromLocalFile(dirPath));
}

void ArchiveBackend::browseTo(const QString &dirPath)
{
    QDir dir(dirPath);
    if (!dir.exists())
        return;

    m_browsePath = dir.absolutePath();
    QVariantList list;
    const QFileInfoList entries = dir.entryInfoList(QDir::Dirs | QDir::Files | QDir::NoDotAndDotDot,
                                                    QDir::DirsFirst | QDir::Name | QDir::IgnoreCase);
    for (const QFileInfo &fi : entries) {
        QVariantMap m;
        m.insert(QStringLiteral("name"), fi.fileName());
        m.insert(QStringLiteral("path"), fi.absoluteFilePath());
        m.insert(QStringLiteral("isDir"), fi.isDir());
        m.insert(QStringLiteral("sizeText"), fi.isDir() ? QStringLiteral("Folder") : formatSize(fi.size()));
        m.insert(QStringLiteral("isArchive"), !fi.isDir() && isArchiveFileName(fi.fileName()));
        list.append(m);
    }
    m_browseEntries = list;
    emit browseChanged();
}

void ArchiveBackend::browseUp()
{
    QDir dir(m_browsePath);
    if (dir.cdUp()) {
        browseTo(dir.absolutePath());
    }
}

void ArchiveBackend::browseHome()
{
    browseTo(QDir::homePath());
}

void ArchiveBackend::applyFilter()
{
    const QString q = m_searchQuery.trimmed().toLower();
    if (q.isEmpty()) {
        m_filteredEntries = m_allEntries;
    } else {
        QVariantList out;
        for (const QVariant &v : m_allEntries) {
            if (v.toMap().value(QStringLiteral("name")).toString().toLower().contains(q)) {
                out.append(v);
            }
        }
        m_filteredEntries = out;
    }
    emit entriesChanged();
}

void ArchiveBackend::setBusy(bool b)
{
    if (m_busy == b)
        return;
    m_busy = b;
    emit busyChanged();
}

void ArchiveBackend::setStatus(const QString &text)
{
    if (m_statusText == text)
        return;
    m_statusText = text;
    emit statusTextChanged();
}

void ArchiveBackend::runWorker(const QString &program, const QStringList &args,
                               std::function<void(int, const QByteArray &, const QByteArray &)> onDone)
{
    if (m_proc) {
        m_proc->deleteLater();
    }
    m_proc = new QProcess(this);
    connect(m_proc, qOverload<int, QProcess::ExitStatus>(&QProcess::finished),
            this, [this, onDone](int code, QProcess::ExitStatus) {
                const QByteArray out = m_proc->readAllStandardOutput();
                const QByteArray err = m_proc->readAllStandardError();
                onDone(code, out, err);
            });
    m_proc->start(program, args);
}

QString ArchiveBackend::detectFormat(const QString &path)
{
    const QString low = path.toLower();
    if (low.endsWith(QLatin1String(".zip"))) return QStringLiteral("ZIP");
    if (low.endsWith(QLatin1String(".tar.gz")) || low.endsWith(QLatin1String(".tgz"))) return QStringLiteral("TAR.GZ");
    if (low.endsWith(QLatin1String(".tar.xz")) || low.endsWith(QLatin1String(".txz"))) return QStringLiteral("TAR.XZ");
    if (low.endsWith(QLatin1String(".tar.bz2")) || low.endsWith(QLatin1String(".tbz2"))) return QStringLiteral("TAR.BZ2");
    if (low.endsWith(QLatin1String(".tar"))) return QStringLiteral("TAR");
    if (low.endsWith(QLatin1String(".7z"))) return QStringLiteral("7Z");
    return QStringLiteral("ARCHIVE");
}

bool ArchiveBackend::isArchiveFileName(const QString &name)
{
    const QString low = name.toLower();
    return low.endsWith(QLatin1String(".zip")) || low.endsWith(QLatin1String(".tar"))
           || low.endsWith(QLatin1String(".tar.gz")) || low.endsWith(QLatin1String(".tgz"))
           || low.endsWith(QLatin1String(".tar.xz")) || low.endsWith(QLatin1String(".txz"))
           || low.endsWith(QLatin1String(".tar.bz2")) || low.endsWith(QLatin1String(".tbz2"))
           || low.endsWith(QLatin1String(".7z"));
}

QString ArchiveBackend::formatSize(qint64 bytes)
{
    if (bytes < 1024)
        return QStringLiteral("%1 B").arg(bytes);
    if (bytes < 1024 * 1024)
        return QStringLiteral("%1 KB").arg(bytes / 1024.0, 0, 'f', 1);
    if (bytes < 1024LL * 1024 * 1024)
        return QStringLiteral("%1 MB").arg(bytes / (1024.0 * 1024.0), 0, 'f', 2);
    return QStringLiteral("%1 GB").arg(bytes / (1024.0 * 1024.0 * 1024.0), 0, 'f', 2);
}
