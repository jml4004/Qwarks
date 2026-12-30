#pragma once

#include <QObject>
#include <QProcess>
#include <QSet>
#include <QString>
#include <QStringList>
#include <QVariantList>

class WelcomeBackend : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString distroVersion READ distroVersion CONSTANT)
    Q_PROPERTY(QStringList categories READ categories CONSTANT)
    Q_PROPERTY(QString activeCategory READ activeCategory WRITE setActiveCategory NOTIFY activeCategoryChanged)
    Q_PROPERTY(QVariantList visibleApps READ visibleApps NOTIFY catalogChanged)
    Q_PROPERTY(QVariantList selectedApps READ selectedApps NOTIFY selectionChanged)
    Q_PROPERTY(int selectedCount READ selectedCount NOTIFY selectionChanged)
    Q_PROPERTY(QString installCommandPreview READ installCommandPreview NOTIFY selectionChanged)

    Q_PROPERTY(bool showOnStartup READ showOnStartup WRITE setShowOnStartup NOTIFY showOnStartupChanged)
    Q_PROPERTY(bool darkMode READ darkMode WRITE setDarkMode NOTIFY darkModeChanged)

    Q_PROPERTY(bool installing READ installing NOTIFY installStateChanged)
    Q_PROPERTY(bool installFinished READ installFinished NOTIFY installStateChanged)
    Q_PROPERTY(bool installSuccess READ installSuccess NOTIFY installStateChanged)
    Q_PROPERTY(QString installStatus READ installStatus NOTIFY installStateChanged)
    Q_PROPERTY(QString installLog READ installLog NOTIFY installLogChanged)

public:
    explicit WelcomeBackend(QObject *parent = nullptr);
    ~WelcomeBackend() override;

    static bool shouldAutostart();

    QString distroVersion() const { return QStringLiteral("Qwarks 0.1 · Debian Testing"); }
    QStringList categories() const { return m_categories; }
    QString activeCategory() const { return m_activeCategory; }
    void setActiveCategory(const QString &cat);

    QVariantList visibleApps() const { return m_visibleApps; }
    QVariantList selectedApps() const { return m_selectedApps; }
    int selectedCount() const { return m_selectedIds.size(); }
    QString installCommandPreview() const;

    bool showOnStartup() const { return m_showOnStartup; }
    void setShowOnStartup(bool v);

    bool darkMode() const { return m_darkMode; }
    void setDarkMode(bool v);

    bool installing() const { return m_installing; }
    bool installFinished() const { return m_installFinished; }
    bool installSuccess() const { return m_installSuccess; }
    QString installStatus() const { return m_installStatus; }
    QString installLog() const { return m_installLog; }

    Q_INVOKABLE void toggleApp(const QString &id);
    Q_INVOKABLE void applyPreset(const QString &presetName);
    Q_INVOKABLE void clearSelection();
    Q_INVOKABLE void startInstall();
    Q_INVOKABLE void cancelInstall();
    Q_INVOKABLE void copyInstallCommand();
    Q_INVOKABLE void launchQwarksApp(const QString &binaryName);

signals:
    void activeCategoryChanged();
    void catalogChanged();
    void selectionChanged();
    void showOnStartupChanged();
    void darkModeChanged();
    void installStateChanged();
    void installLogChanged();

private:
    struct AppItem {
        QString id;
        QString name;
        QString category;
        QString source; // "APT" or "Flatpak"
        QString packageSpec;
        QString checkPkg; // dpkg package or flatpak id
        QString badge;
        QString color;
        QString description;
        bool recommended = false;
    };

    void buildCatalog();
    void detectInstalledPackages();
    void rebuildModels();
    void appendLog(const QString &chunk);
    QString buildInstallShellScript() const;

    QStringList m_categories;
    QString m_activeCategory = QStringLiteral("Browsers");
    QList<AppItem> m_catalog;
    QSet<QString> m_installedApt;
    QSet<QString> m_installedFlatpak;
    QSet<QString> m_selectedIds;

    QVariantList m_visibleApps;
    QVariantList m_selectedApps;

    bool m_showOnStartup = true;
    bool m_darkMode = false;

    bool m_installing = false;
    bool m_installFinished = false;
    bool m_installSuccess = false;
    QString m_installStatus = QStringLiteral("Ready to install your selected apps");
    QString m_installLog;

    QProcess *m_installProc = nullptr;
};
