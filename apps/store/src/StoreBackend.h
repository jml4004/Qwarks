#pragma once

#include <QObject>
#include <QProcess>
#include <QSet>
#include <QString>
#include <QVariantList>

class StoreBackend : public QObject
{
    Q_OBJECT

    Q_PROPERTY(QVariantList featuredApps READ featuredApps NOTIFY catalogChanged)
    Q_PROPERTY(QVariantList searchResults READ searchResults NOTIFY searchChanged)
    Q_PROPERTY(QVariantList installedPackages READ installedPackages NOTIFY installedChanged)
    Q_PROPERTY(QVariantList pendingUpdates READ pendingUpdates NOTIFY updatesChanged)
    Q_PROPERTY(bool searching READ searching NOTIFY searchChanged)
    Q_PROPERTY(bool checkingUpdates READ checkingUpdates NOTIFY updatesChanged)
    Q_PROPERTY(bool taskRunning READ taskRunning NOTIFY taskChanged)
    Q_PROPERTY(QString taskLabel READ taskLabel NOTIFY taskChanged)
    Q_PROPERTY(QString taskLog READ taskLog NOTIFY taskChanged)
    Q_PROPERTY(bool hasFlatpak READ hasFlatpak CONSTANT)

public:
    explicit StoreBackend(QObject *parent = nullptr);

    QVariantList featuredApps() const { return m_featuredApps; }
    QVariantList searchResults() const { return m_searchResults; }
    QVariantList installedPackages() const { return m_installedPackages; }
    QVariantList pendingUpdates() const { return m_pendingUpdates; }
    bool searching() const { return m_searching; }
    bool checkingUpdates() const { return m_checkingUpdates; }
    bool taskRunning() const { return m_taskRunning; }
    QString taskLabel() const { return m_taskLabel; }
    QString taskLog() const { return m_taskLog; }
    bool hasFlatpak() const { return m_hasFlatpak; }

    Q_INVOKABLE void refreshInstalledStatus();
    Q_INVOKABLE void searchApt(const QString &query);
    Q_INVOKABLE void checkUpdates();
    Q_INVOKABLE void installPackage(const QString &pkgName);
    Q_INVOKABLE void removePackage(const QString &pkgName);
    Q_INVOKABLE void upgradeSystem();
    Q_INVOKABLE void clearTaskLog();

signals:
    void catalogChanged();
    void searchChanged();
    void installedChanged();
    void updatesChanged();
    void taskChanged();
    void statusToast(const QString &message, bool isError = false);

private:
    void buildFeaturedCatalog();
    void runPrivilegedApt(const QString &label, const QStringList &aptArgs);

    QSet<QString> m_installedSet;
    QVariantList m_featuredApps;
    QVariantList m_searchResults;
    QVariantList m_installedPackages;
    QVariantList m_pendingUpdates;

    bool m_searching = false;
    bool m_checkingUpdates = false;
    bool m_taskRunning = false;
    QString m_taskLabel;
    QString m_taskLog;
    bool m_hasFlatpak = false;
};
