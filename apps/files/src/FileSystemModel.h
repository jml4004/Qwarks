#pragma once

#include <QAbstractListModel>
#include <QFileSystemWatcher>
#include <QMimeDatabase>
#include <QString>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>
#include <QVector>

class FileSystemModel : public QAbstractListModel
{
    Q_OBJECT

    Q_PROPERTY(QString currentPath READ currentPath NOTIFY currentPathChanged)
    Q_PROPERTY(QVariantList breadcrumbs READ breadcrumbs NOTIFY currentPathChanged)
    Q_PROPERTY(bool canGoBack READ canGoBack NOTIFY historyChanged)
    Q_PROPERTY(bool canGoForward READ canGoForward NOTIFY historyChanged)
    Q_PROPERTY(bool canGoUp READ canGoUp NOTIFY currentPathChanged)

    Q_PROPERTY(bool showHidden READ showHidden WRITE setShowHidden NOTIFY filterChanged)
    Q_PROPERTY(QString searchQuery READ searchQuery WRITE setSearchQuery NOTIFY filterChanged)
    Q_PROPERTY(QString sortBy READ sortBy WRITE setSortBy NOTIFY sortChanged)
    Q_PROPERTY(bool sortAscending READ sortAscending WRITE setSortAscending NOTIFY sortChanged)

    Q_PROPERTY(int itemCount READ rowCount NOTIFY itemsChanged)
    Q_PROPERTY(bool isTrash READ isTrash NOTIFY currentPathChanged)

    Q_PROPERTY(QVariantList places READ places NOTIFY placesChanged)
    Q_PROPERTY(QVariantList devices READ devices NOTIFY devicesChanged)

    Q_PROPERTY(bool hasClipboard READ hasClipboard NOTIFY clipboardChanged)
    Q_PROPERTY(bool clipboardIsCut READ clipboardIsCut NOTIFY clipboardChanged)
    Q_PROPERTY(QString clipboardSummary READ clipboardSummary NOTIFY clipboardChanged)

public:
    enum Roles {
        NameRole = Qt::UserRole + 1,
        FilePathRole,
        IsDirRole,
        IsHiddenRole,
        IsSymlinkRole,
        SizeBytesRole,
        SizeDisplayRole,
        ModifiedTimestampRole,
        ModifiedDisplayRole,
        MimeTypeRole,
        TypeLabelRole,
        IconNameRole,
        IsImageRole,
        IsTextRole
    };

    explicit FileSystemModel(QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role = Qt::DisplayRole) const override;
    QHash<int, QByteArray> roleNames() const override;

    QString currentPath() const { return m_currentPath; }
    QVariantList breadcrumbs() const;
    bool canGoBack() const { return m_historyIndex > 0; }
    bool canGoForward() const { return m_historyIndex >= 0 && m_historyIndex + 1 < m_history.size(); }
    bool canGoUp() const;

    bool showHidden() const { return m_showHidden; }
    void setShowHidden(bool show);
    QString searchQuery() const { return m_searchQuery; }
    void setSearchQuery(const QString &query);
    QString sortBy() const { return m_sortBy; }
    void setSortBy(const QString &field);
    bool sortAscending() const { return m_sortAscending; }
    void setSortAscending(bool asc);

    bool isTrash() const;
    QVariantList places() const { return m_places; }
    QVariantList devices() const { return m_devices; }

    bool hasClipboard() const { return !m_clipboardPaths.isEmpty(); }
    bool clipboardIsCut() const { return m_clipboardCut; }
    QString clipboardSummary() const;

    Q_INVOKABLE bool navigateTo(const QString &path, bool recordHistory = true);
    Q_INVOKABLE void goBack();
    Q_INVOKABLE void goForward();
    Q_INVOKABLE void goUp();
    Q_INVOKABLE void refresh();
    Q_INVOKABLE void refreshDevices();

    Q_INVOKABLE void openItem(const QString &filePath);
    Q_INVOKABLE void openInTerminal(const QString &dirPath = QString());
    Q_INVOKABLE void copyPathToSystemClipboard(const QString &filePath);

    Q_INVOKABLE bool createFolder(const QString &name);
    Q_INVOKABLE bool createFile(const QString &name);
    Q_INVOKABLE bool renameItem(const QString &oldPath, const QString &newName);
    Q_INVOKABLE void copyToClipboard(const QString &filePath);
    Q_INVOKABLE void cutToClipboard(const QString &filePath);
    Q_INVOKABLE bool paste();
    Q_INVOKABLE bool moveToTrash(const QString &filePath);
    Q_INVOKABLE bool deletePermanently(const QString &filePath);

    Q_INVOKABLE QVariantMap fileDetails(const QString &filePath) const;
    Q_INVOKABLE QString readTextPreview(const QString &filePath) const;

signals:
    void currentPathChanged();
    void historyChanged();
    void filterChanged();
    void sortChanged();
    void itemsChanged();
    void placesChanged();
    void devicesChanged();
    void clipboardChanged();
    void statusToast(const QString &message, bool isError = false);

private:
    struct FileEntry {
        QString name;
        QString filePath;
        bool isDir = false;
        bool isHidden = false;
        bool isSymlink = false;
        qint64 sizeBytes = 0;
        QString sizeDisplay;
        qint64 modifiedTs = 0;
        QString modifiedDisplay;
        QString mimeType;
        QString typeLabel;
        QString iconName;
        bool isImage = false;
        bool isText = false;
    };

    void loadDirectory();
    void rebuildEntries();
    void buildPlaces();
    void updateWatcher();

    static QString formatBytes(qint64 bytes);
    static QString resolveIconName(const QFileInfo &fi, const QMimeType &mime);
    static QString resolveTypeLabel(const QFileInfo &fi, const QMimeType &mime);
    static bool copyPathRecursive(const QString &src, const QString &dst);
    static QString uniqueDestination(const QString &dirPath, const QString &baseName);

    QString m_currentPath;
    QStringList m_history;
    int m_historyIndex = -1;

    bool m_showHidden = false;
    QString m_searchQuery;
    QString m_sortBy = QStringLiteral("name");
    bool m_sortAscending = true;

    QVector<FileEntry> m_allEntries;
    QVector<FileEntry> m_visibleEntries;
    QVariantList m_places;
    QVariantList m_devices;

    QStringList m_clipboardPaths;
    bool m_clipboardCut = false;

    QFileSystemWatcher m_watcher;
    QMimeDatabase m_mimeDb;
};
