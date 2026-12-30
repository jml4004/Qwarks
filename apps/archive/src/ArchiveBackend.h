#pragma once

#include <QObject>
#include <QProcess>
#include <QString>
#include <QVariantList>
#include <functional>

class ArchiveBackend : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString archivePath READ archivePath NOTIFY archiveChanged)
    Q_PROPERTY(QString archiveName READ archiveName NOTIFY archiveChanged)
    Q_PROPERTY(QString archiveFormat READ archiveFormat NOTIFY archiveChanged)
    Q_PROPERTY(QString archiveSizeText READ archiveSizeText NOTIFY archiveChanged)
    Q_PROPERTY(QVariantList entries READ entries NOTIFY entriesChanged)
    Q_PROPERTY(int totalEntries READ totalEntries NOTIFY archiveChanged)
    Q_PROPERTY(QString totalUncompressedText READ totalUncompressedText NOTIFY archiveChanged)
    Q_PROPERTY(QString searchQuery READ searchQuery WRITE setSearchQuery NOTIFY searchQueryChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(QString statusText READ statusText NOTIFY statusTextChanged)
    Q_PROPERTY(QString lastExtractedDir READ lastExtractedDir NOTIFY lastExtractedDirChanged)
    Q_PROPERTY(QVariantList stagedPaths READ stagedPaths NOTIFY stagedPathsChanged)
    Q_PROPERTY(QString browsePath READ browsePath NOTIFY browseChanged)
    Q_PROPERTY(QVariantList browseEntries READ browseEntries NOTIFY browseChanged)

public:
    explicit ArchiveBackend(QObject *parent = nullptr);
    ~ArchiveBackend() override;

    QString archivePath() const { return m_archivePath; }
    QString archiveName() const { return m_archiveName; }
    QString archiveFormat() const { return m_archiveFormat; }
    QString archiveSizeText() const { return m_archiveSizeText; }
    QVariantList entries() const { return m_filteredEntries; }
    int totalEntries() const { return m_allEntries.size(); }
    QString totalUncompressedText() const { return m_totalUncompressedText; }
    QString searchQuery() const { return m_searchQuery; }
    bool busy() const { return m_busy; }
    QString statusText() const { return m_statusText; }
    QString lastExtractedDir() const { return m_lastExtractedDir; }
    QVariantList stagedPaths() const { return m_stagedPaths; }
    QString browsePath() const { return m_browsePath; }
    QVariantList browseEntries() const { return m_browseEntries; }

    Q_INVOKABLE void setSearchQuery(const QString &query);
    Q_INVOKABLE void openArchive(const QString &path);
    Q_INVOKABLE void extractAll(const QString &destDir);
    Q_INVOKABLE void addStagedPath(const QString &path);
    Q_INVOKABLE void removeStagedPath(int index);
    Q_INVOKABLE void clearStagedPaths();
    Q_INVOKABLE void createArchive(const QString &outputDir, const QString &fileName, const QString &format);
    Q_INVOKABLE void openFolderInFiles(const QString &dirPath);

    Q_INVOKABLE void browseTo(const QString &dirPath);
    Q_INVOKABLE void browseUp();
    Q_INVOKABLE void browseHome();

signals:
    void archiveChanged();
    void entriesChanged();
    void searchQueryChanged();
    void busyChanged();
    void statusTextChanged();
    void lastExtractedDirChanged();
    void stagedPathsChanged();
    void browseChanged();

private:
    void applyFilter();
    void setBusy(bool b);
    void setStatus(const QString &text);
    void runWorker(const QString &program, const QStringList &args,
                   std::function<void(int, const QByteArray &, const QByteArray &)> onDone);
    static QString detectFormat(const QString &path);
    static bool isArchiveFileName(const QString &name);
    static QString formatSize(qint64 bytes);

    QString m_archivePath;
    QString m_archiveName;
    QString m_archiveFormat;
    QString m_archiveSizeText;
    QString m_totalUncompressedText;

    QVariantList m_allEntries;
    QVariantList m_filteredEntries;
    QString m_searchQuery;

    bool m_busy = false;
    QString m_statusText = QStringLiteral("Open an archive or create a new one");
    QString m_lastExtractedDir;
    QVariantList m_stagedPaths;

    QString m_browsePath;
    QVariantList m_browseEntries;

    QProcess *m_proc = nullptr;
};
