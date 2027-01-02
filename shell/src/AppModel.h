#pragma once

#include <QAbstractListModel>
#include <QFileSystemWatcher>
#include <QString>
#include <QStringList>
#include <QTimer>
#include <QVariantList>
#include <QVector>

class ToplevelManager;

struct AppEntry
{
    QString id;
    QString name;
    QString comment;
    QString icon;
    QString exec;
    QString category;
    bool terminal = false;
};

class AppModel : public QAbstractListModel
{
    Q_OBJECT
    Q_PROPERTY(QString searchQuery READ searchQuery WRITE setSearchQuery NOTIFY searchQueryChanged)
    Q_PROPERTY(QString selectedCategory READ selectedCategory WRITE setSelectedCategory NOTIFY selectedCategoryChanged)
    Q_PROPERTY(QStringList categories READ categories CONSTANT)
    Q_PROPERTY(QVariantList dockApps READ dockApps NOTIFY dockAppsChanged)

public:
    enum Roles {
        IdRole = Qt::UserRole + 1,
        NameRole,
        CommentRole,
        IconRole,
        ExecRole,
        CategoryRole,
    };

    explicit AppModel(QObject *parent = nullptr);

    void setToplevelManager(ToplevelManager *manager);

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role = Qt::DisplayRole) const override;
    QHash<int, QByteArray> roleNames() const override;

    QString searchQuery() const { return m_searchQuery; }
    void setSearchQuery(const QString &query);

    QString selectedCategory() const { return m_selectedCategory; }
    void setSelectedCategory(const QString &category);

    QStringList categories() const;
    QVariantList dockApps() const { return m_dockApps; }

    Q_INVOKABLE void reload();
    Q_INVOKABLE bool launch(const QString &execCommand, bool inTerminal = false) const;
    Q_INVOKABLE void launchOrFocus(const QString &appId, const QString &execCommand) const;
    Q_INVOKABLE void activateDockItem(const QString &appId, const QString &execCommand, qulonglong windowId) const;
    Q_INVOKABLE void focusWindow(qulonglong windowId) const;
    Q_INVOKABLE void minimizeWindow(qulonglong windowId) const;
    Q_INVOKABLE void closeWindow(qulonglong windowId) const;

    Q_INVOKABLE bool isPinned(const QString &appId) const;
    Q_INVOKABLE void pinApp(const QString &appId);
    Q_INVOKABLE void unpinApp(const QString &appId);
    Q_INVOKABLE void togglePin(const QString &appId);

signals:
    void searchQueryChanged();
    void selectedCategoryChanged();
    void dockAppsChanged();

private:
    void loadPinnedIds();
    void savePinnedIds() const;
    void scanApplications();
    void rebuildFiltered();
    void buildDockApps();
    const AppEntry *findAppEntry(const QString &idOrAppId) const;
    static QString mapCategory(const QString &rawCategories);
    static QString cleanExec(const QString &execLine);

    ToplevelManager *m_toplevels = nullptr;
    QStringList m_pinnedIds;
    QVector<AppEntry> m_allApps;
    QVector<AppEntry> m_filteredApps;
    QVariantList m_dockApps;
    QString m_searchQuery;
    QString m_selectedCategory = QStringLiteral("All");
    QFileSystemWatcher m_watcher;
    QTimer m_reloadTimer;
};
