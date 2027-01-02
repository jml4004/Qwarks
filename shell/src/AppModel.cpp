#include "AppModel.h"
#include "ToplevelManager.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QProcess>
#include <QProcessEnvironment>
#include <QRegularExpression>
#include <QSet>
#include <QSettings>
#include <QStandardPaths>
#include <QTextStream>
#include <QVariantMap>
#include <algorithm>

namespace {

QString extractExecBase(const QString &execCmd)
{
    const QStringList parts = QProcess::splitCommand(execCmd);
    for (const QString &p : parts) {
        if (p == QLatin1String("env") || p.contains(QLatin1Char('='))) continue;
        return QFileInfo(p).fileName().toLower();
    }
    return {};
}

bool idsMatch(const QString &a, const QString &b)
{
    const QString la = a.trimmed().toLower();
    const QString lb = b.trimmed().toLower();
    if (la.isEmpty() || lb.isEmpty()) return false;
    if (la == lb) return true;
    if (la.endsWith(QLatin1Char('.') + lb) || lb.endsWith(QLatin1Char('.') + la)) return true;
    if (la.startsWith(QStringLiteral("firefox")) && lb.startsWith(QStringLiteral("firefox"))) return true;
    if (la.contains(QStringLiteral("horizon")) && lb.contains(QStringLiteral("horizon"))) return true;
    if (la.contains(QStringLiteral("calamares")) && lb.contains(QStringLiteral("calamares"))) return true;
    return false;
}

} // namespace

AppModel::AppModel(QObject *parent)
    : QAbstractListModel(parent)
{
    loadPinnedIds();

    m_reloadTimer.setSingleShot(true);
    m_reloadTimer.setInterval(400);
    connect(&m_reloadTimer, &QTimer::timeout, this, &AppModel::reload);
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, [this]() {
        m_reloadTimer.start();
    });

    const QStringList watchDirs = {
        QDir::homePath() + QStringLiteral("/.local/share/applications"),
        QDir::homePath() + QStringLiteral("/.local/share/flatpak/exports/share/applications"),
        QStringLiteral("/var/lib/flatpak/exports/share/applications"),
        QStringLiteral("/usr/local/share/applications"),
        QStringLiteral("/usr/share/applications"),
    };
    for (const QString &d : watchDirs) {
        if (QDir(d).exists()) {
            m_watcher.addPath(d);
        }
    }

    reload();
}

void AppModel::setToplevelManager(ToplevelManager *manager)
{
    if (m_toplevels == manager) return;
    m_toplevels = manager;
    if (m_toplevels) {
        connect(m_toplevels, &ToplevelManager::toplevelsChanged, this, &AppModel::buildDockApps);
    }
    buildDockApps();
}

void AppModel::loadPinnedIds()
{
    QSettings cfg(QStringLiteral("Qwarks"), QStringLiteral("Dock"));
    if (cfg.contains(QStringLiteral("pinnedApps"))) {
        m_pinnedIds = cfg.value(QStringLiteral("pinnedApps")).toStringList();
        return;
    }
    m_pinnedIds = {
        QStringLiteral("qwarks-files"),
        QStringLiteral("qwarks-terminal"),
        QStringLiteral("horizon-mail"),
        QStringLiteral("qwarks-store"),
        QStringLiteral("qwarks-notes"),
        QStringLiteral("qwarks-photos"),
        QStringLiteral("qwarks-settings"),
        QStringLiteral("qwarks-monitor"),
    };
}

void AppModel::savePinnedIds() const
{
    QSettings cfg(QStringLiteral("Qwarks"), QStringLiteral("Dock"));
    cfg.setValue(QStringLiteral("pinnedApps"), m_pinnedIds);
}

int AppModel::rowCount(const QModelIndex &parent) const
{
    return parent.isValid() ? 0 : m_filteredApps.size();
}

QVariant AppModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() < 0 || index.row() >= m_filteredApps.size()) {
        return {};
    }

    const AppEntry &app = m_filteredApps.at(index.row());
    switch (role) {
    case IdRole:       return app.id;
    case NameRole:     return app.name;
    case CommentRole:  return app.comment;
    case IconRole:     return app.icon;
    case ExecRole:     return app.exec;
    case CategoryRole: return app.category;
    default:           return {};
    }
}

QHash<int, QByteArray> AppModel::roleNames() const
{
    return {
        { IdRole, "appId" },
        { NameRole, "name" },
        { CommentRole, "comment" },
        { IconRole, "iconName" },
        { ExecRole, "execCmd" },
        { CategoryRole, "category" },
    };
}

void AppModel::setSearchQuery(const QString &query)
{
    if (m_searchQuery == query) return;
    m_searchQuery = query;
    emit searchQueryChanged();
    rebuildFiltered();
}

void AppModel::setSelectedCategory(const QString &category)
{
    if (m_selectedCategory == category) return;
    m_selectedCategory = category;
    emit selectedCategoryChanged();
    rebuildFiltered();
}

QStringList AppModel::categories() const
{
    return {
        QStringLiteral("All"),
        QStringLiteral("Internet"),
        QStringLiteral("Utilities"),
        QStringLiteral("Media"),
        QStringLiteral("Development"),
        QStringLiteral("System"),
    };
}

void AppModel::reload()
{
    scanApplications();
    rebuildFiltered();
    buildDockApps();
}

QString AppModel::mapCategory(const QString &rawCategories)
{
    const QString lower = rawCategories.toLower();
    if (lower.contains(QStringLiteral("network")) || lower.contains(QStringLiteral("webbrowser"))
        || lower.contains(QStringLiteral("email"))) {
        return QStringLiteral("Internet");
    }
    if (lower.contains(QStringLiteral("audiovideo")) || lower.contains(QStringLiteral("audio"))
        || lower.contains(QStringLiteral("video")) || lower.contains(QStringLiteral("graphics"))) {
        return QStringLiteral("Media");
    }
    if (lower.contains(QStringLiteral("development")) || lower.contains(QStringLiteral("ide"))) {
        return QStringLiteral("Development");
    }
    if (lower.contains(QStringLiteral("system")) || lower.contains(QStringLiteral("settings"))) {
        return QStringLiteral("System");
    }
    return QStringLiteral("Utilities");
}

QString AppModel::cleanExec(const QString &execLine)
{
    QString cleaned = execLine;
    static const QRegularExpression fieldCodes(QStringLiteral(R"(\s+%[fFuUdDnNickvm])"));
    cleaned.remove(fieldCodes);
    return cleaned.trimmed();
}

void AppModel::scanApplications()
{
    m_allApps.clear();
    QSet<QString> seenIds;

    const QStringList searchDirs = {
        QDir::homePath() + QStringLiteral("/.local/share/applications"),
        QDir::homePath() + QStringLiteral("/.local/share/flatpak/exports/share/applications"),
        QStringLiteral("/var/lib/flatpak/exports/share/applications"),
        QStringLiteral("/usr/local/share/applications"),
        QStringLiteral("/usr/share/applications"),
    };

    for (const QString &dirPath : searchDirs) {
        QDir dir(dirPath);
        if (!dir.exists()) continue;

        const QFileInfoList files = dir.entryInfoList({ QStringLiteral("*.desktop") }, QDir::Files);
        for (const QFileInfo &fi : files) {
            const QString id = fi.completeBaseName();
            if (seenIds.contains(id)) continue;

            QFile file(fi.absoluteFilePath());
            if (!file.open(QIODevice::ReadOnly | QIODevice::Text)) continue;

            bool inDesktopEntry = false;
            bool noDisplay = false;
            bool hidden = false;
            bool isApp = false;
            AppEntry entry;
            entry.id = id;

            QTextStream in(&file);
            while (!in.atEnd()) {
                const QString line = in.readLine().trimmed();
                if (line.isEmpty() || line.startsWith(QLatin1Char('#'))) continue;
                if (line.startsWith(QLatin1Char('[')) && line.endsWith(QLatin1Char(']'))) {
                    inDesktopEntry = (line == QStringLiteral("[Desktop Entry]"));
                    continue;
                }
                if (!inDesktopEntry) continue;

                const int eq = line.indexOf(QLatin1Char('='));
                if (eq <= 0) continue;
                const QString key = line.left(eq).trimmed();
                const QString val = line.mid(eq + 1).trimmed();

                if (key == QStringLiteral("Type")) {
                    isApp = (val == QStringLiteral("Application"));
                } else if (key == QStringLiteral("NoDisplay")) {
                    noDisplay = (val.compare(QStringLiteral("true"), Qt::CaseInsensitive) == 0);
                } else if (key == QStringLiteral("Hidden")) {
                    hidden = (val.compare(QStringLiteral("true"), Qt::CaseInsensitive) == 0);
                } else if (key == QStringLiteral("Name") && entry.name.isEmpty()) {
                    entry.name = val;
                } else if (key == QStringLiteral("Comment") && entry.comment.isEmpty()) {
                    entry.comment = val;
                } else if (key == QStringLiteral("Icon")) {
                    entry.icon = val;
                } else if (key == QStringLiteral("Exec")) {
                    entry.exec = cleanExec(val);
                } else if (key == QStringLiteral("Categories")) {
                    entry.category = mapCategory(val);
                } else if (key == QStringLiteral("Terminal")) {
                    entry.terminal = (val.compare(QStringLiteral("true"), Qt::CaseInsensitive) == 0);
                }
            }

            if (isApp && !noDisplay && !hidden && !entry.name.isEmpty() && !entry.exec.isEmpty()) {
                if (entry.category.isEmpty()) entry.category = QStringLiteral("Utilities");
                if (entry.icon.isEmpty()) entry.icon = entry.id;
                seenIds.insert(id);
                m_allApps.append(entry);
            }
        }
    }

    std::sort(m_allApps.begin(), m_allApps.end(), [](const AppEntry &a, const AppEntry &b) {
        return a.name.compare(b.name, Qt::CaseInsensitive) < 0;
    });
}

void AppModel::rebuildFiltered()
{
    beginResetModel();
    m_filteredApps.clear();

    const QString query = m_searchQuery.trimmed().toLower();
    const bool filterCategory = !m_selectedCategory.isEmpty() && m_selectedCategory != QStringLiteral("All");

    for (const AppEntry &app : m_allApps) {
        if (filterCategory && app.category != m_selectedCategory) continue;
        if (!query.isEmpty()) {
            const bool matches = app.name.toLower().contains(query)
                || app.comment.toLower().contains(query)
                || app.id.toLower().contains(query);
            if (!matches) continue;
        }
        m_filteredApps.append(app);
    }

    endResetModel();
}

const AppEntry *AppModel::findAppEntry(const QString &idOrAppId) const
{
    if (idOrAppId.isEmpty()) return nullptr;
    for (const AppEntry &e : m_allApps) {
        if (idsMatch(e.id, idOrAppId)) return &e;
    }
    for (const AppEntry &e : m_allApps) {
        const QString base = extractExecBase(e.exec);
        if (!base.isEmpty() && idsMatch(base, idOrAppId)) return &e;
    }
    return nullptr;
}

void AppModel::buildDockApps()
{
    m_dockApps.clear();

    const QVector<ToplevelInfo> openWins = m_toplevels ? m_toplevels->toplevels() : QVector<ToplevelInfo>{};
    QSet<quint64> claimedWinIds;

    auto findDefaultMeta = [](const QString &pinId, QString &label, QString &icon, QString &exec) {
        struct Fallback { const char *id; const char *name; const char *icon; const char *exec; };
        static const Fallback table[] = {
            { "qwarks-files",      "Files",           "qwarks-files",      "qwarks-files" },
            { "qwarks-terminal",   "Terminal",        "qwarks-terminal",   "qwarks-terminal" },
            { "horizon-mail",      "Horizon Mail",    "horizon-mail",      "horizon-mail" },
            { "qwarks-store",      "Software Center", "qwarks-store",      "qwarks-store" },
            { "qwarks-notes",      "Notes",           "qwarks-notes",      "qwarks-notes" },
            { "qwarks-editor",     "Text Editor",     "qwarks-editor",     "qwarks-editor" },
            { "qwarks-photos",     "Photos",          "qwarks-photos",     "qwarks-photos" },
            { "qwarks-music",      "Music",           "qwarks-music",      "qwarks-music" },
            { "qwarks-videos",     "Videos",          "qwarks-videos",     "qwarks-videos" },
            { "qwarks-calculator", "Calculator",      "qwarks-calculator", "qwarks-calculator" },
            { "qwarks-capture",    "Capture",         "qwarks-capture",    "qwarks-capture" },
            { "qwarks-clock",      "Clock",           "qwarks-clock",      "qwarks-clock" },
            { "qwarks-archive",    "Archive Manager", "qwarks-archive",    "qwarks-archive" },
            { "qwarks-settings",   "Settings",        "qwarks-settings",   "qwarks-settings" },
            { "qwarks-monitor",    "System Monitor",  "qwarks-monitor",    "qwarks-monitor" },
            { "qwarks-welcome",    "Welcome",         "qwarks-welcome",    "qwarks-welcome" },
            { "install-qwarks",    "Install Qwarks",  "install-qwarks",    "qwarks-install" },
        };
        for (const auto &f : table) {
            if (pinId.compare(QLatin1String(f.id), Qt::CaseInsensitive) == 0) {
                label = QString::fromLatin1(f.name);
                icon = QString::fromLatin1(f.icon);
                exec = QString::fromLatin1(f.exec);
                return;
            }
        }
        label = pinId;
        icon = pinId;
        exec = pinId;
    };

    // 1. Pinned apps (preserving user's custom pin order)
    for (const QString &pinId : m_pinnedIds) {
        QString name, icon, exec;
        QString resolvedId = pinId;

        if (const AppEntry *e = findAppEntry(pinId)) {
            resolvedId = e->id;
            name = e->name;
            // Prefer bespoke Qwarks vector icon key when app is a Qwarks app / Horizon Mail / Install Qwarks
            if (e->id.startsWith(QStringLiteral("qwarks-")) || e->id.contains(QStringLiteral("horizon"), Qt::CaseInsensitive)
                || e->id == QStringLiteral("install-qwarks")) {
                icon = e->id;
            } else {
                icon = e->icon;
            }
            exec = e->exec;
        } else {
            findDefaultMeta(pinId, name, icon, exec);
        }

        const QString execBase = extractExecBase(exec);
        bool running = false;
        bool active = false;
        bool minimized = false;
        quint64 primaryWinId = 0;
        QString winTitle;

        for (const ToplevelInfo &w : openWins) {
            if (idsMatch(w.appId, resolvedId) || idsMatch(w.appId, pinId)
                || (!execBase.isEmpty() && idsMatch(w.appId, execBase))) {
                claimedWinIds.insert(w.id);
                running = true;
                if (w.activated) {
                    active = true;
                    primaryWinId = w.id;
                    minimized = w.minimized;
                    winTitle = w.title;
                } else if (primaryWinId == 0) {
                    primaryWinId = w.id;
                    minimized = w.minimized;
                    winTitle = w.title;
                }
            }
        }

        QVariantMap item;
        item[QStringLiteral("appId")] = resolvedId;
        item[QStringLiteral("name")] = name;
        item[QStringLiteral("iconName")] = icon;
        item[QStringLiteral("execCmd")] = exec;
        item[QStringLiteral("pinned")] = true;
        item[QStringLiteral("running")] = running;
        item[QStringLiteral("active")] = active;
        item[QStringLiteral("minimized")] = minimized;
        item[QStringLiteral("windowId")] = QVariant::fromValue<qulonglong>(primaryWinId);
        item[QStringLiteral("windowTitle")] = winTitle;
        item[QStringLiteral("isFirstUnpinned")] = false;
        m_dockApps.append(item);
    }

    // 2. Dynamic running apps (unpinned windows)
    bool firstUnpinned = true;
    QSet<QString> addedUnpinnedKeys;
    for (const ToplevelInfo &w : openWins) {
        if (claimedWinIds.contains(w.id)) continue;

        const QString key = w.appId.isEmpty() ? QStringLiteral("win-%1").arg(w.id) : w.appId.toLower();
        if (addedUnpinnedKeys.contains(key)) continue;
        addedUnpinnedKeys.insert(key);

        QString resolvedId = w.appId.isEmpty() ? key : w.appId;
        QString name = w.title.isEmpty() ? resolvedId : w.title;
        QString icon = resolvedId;
        QString exec = resolvedId;

        if (const AppEntry *e = findAppEntry(w.appId)) {
            resolvedId = e->id;
            name = e->name;
            icon = (e->id.startsWith(QStringLiteral("qwarks-")) || e->id.contains(QStringLiteral("horizon"), Qt::CaseInsensitive)
                    || e->id == QStringLiteral("install-qwarks")) ? e->id : e->icon;
            exec = e->exec;
        }

        // Aggregate state across all windows sharing this unpinned app key
        bool active = w.activated;
        bool minimized = w.minimized;
        quint64 primaryWinId = w.id;
        QString winTitle = w.title;
        for (const ToplevelInfo &other : openWins) {
            if (other.id == w.id || claimedWinIds.contains(other.id)) continue;
            if (idsMatch(other.appId, w.appId)) {
                if (other.activated) {
                    active = true;
                    minimized = other.minimized;
                    primaryWinId = other.id;
                    winTitle = other.title;
                }
            }
        }

        QVariantMap item;
        item[QStringLiteral("appId")] = resolvedId;
        item[QStringLiteral("name")] = name;
        item[QStringLiteral("iconName")] = icon;
        item[QStringLiteral("execCmd")] = exec;
        item[QStringLiteral("pinned")] = false;
        item[QStringLiteral("running")] = true;
        item[QStringLiteral("active")] = active;
        item[QStringLiteral("minimized")] = minimized;
        item[QStringLiteral("windowId")] = QVariant::fromValue<qulonglong>(primaryWinId);
        item[QStringLiteral("windowTitle")] = winTitle;
        item[QStringLiteral("isFirstUnpinned")] = firstUnpinned;
        firstUnpinned = false;
        m_dockApps.append(item);
    }

    emit dockAppsChanged();
}

bool AppModel::isPinned(const QString &appId) const
{
    for (const QString &p : m_pinnedIds) {
        if (idsMatch(p, appId)) return true;
    }
    return false;
}

void AppModel::pinApp(const QString &appId)
{
    if (appId.trimmed().isEmpty() || isPinned(appId)) return;
    m_pinnedIds.append(appId.trimmed());
    savePinnedIds();
    buildDockApps();
}

void AppModel::unpinApp(const QString &appId)
{
    bool removed = false;
    for (int i = m_pinnedIds.size() - 1; i >= 0; --i) {
        if (idsMatch(m_pinnedIds.at(i), appId)) {
            m_pinnedIds.removeAt(i);
            removed = true;
        }
    }
    if (removed) {
        savePinnedIds();
        buildDockApps();
    }
}

void AppModel::togglePin(const QString &appId)
{
    if (isPinned(appId)) {
        unpinApp(appId);
    } else {
        pinApp(appId);
    }
}

bool AppModel::launch(const QString &execCommand, bool inTerminal) const
{
    if (execCommand.trimmed().isEmpty()) return false;

    // Never leak qwarks-shell's layer-shell integration to launched desktop apps!
    QProcessEnvironment env = QProcessEnvironment::systemEnvironment();
    env.remove(QStringLiteral("QT_WAYLAND_SHELL_INTEGRATION"));

    QProcess proc;
    proc.setProcessEnvironment(env);

    if (inTerminal) {
        const QString term = !QStandardPaths::findExecutable(QStringLiteral("qwarks-terminal")).isEmpty()
            ? QStringLiteral("qwarks-terminal")
            : QStringLiteral("x-terminal-emulator");
        proc.setProgram(term);
        proc.setArguments({ QStringLiteral("-e"), QStringLiteral("sh"), QStringLiteral("-c"), execCommand });
        return proc.startDetached();
    }

    const QStringList parts = QProcess::splitCommand(execCommand);
    if (parts.isEmpty()) return false;
    proc.setProgram(parts.first());
    proc.setArguments(parts.mid(1));
    return proc.startDetached();
}

void AppModel::launchOrFocus(const QString &appId, const QString &execCommand) const
{
    if (m_toplevels) {
        const quint64 winId = m_toplevels->findWindowId(appId, execCommand);
        if (winId != 0 && m_toplevels->focusWindow(winId)) {
            return;
        }
    }
    launch(execCommand);
}

void AppModel::activateDockItem(const QString &appId, const QString &execCommand, qulonglong windowId) const
{
    if (m_toplevels) {
        quint64 targetId = windowId;
        if (targetId == 0) {
            targetId = m_toplevels->findWindowId(appId, execCommand);
        }
        if (targetId != 0 && m_toplevels->activateOrToggle(targetId)) {
            return;
        }
    }
    launch(execCommand);
}

void AppModel::focusWindow(qulonglong windowId) const
{
    if (m_toplevels && windowId != 0) {
        m_toplevels->focusWindow(windowId);
    }
}

void AppModel::minimizeWindow(qulonglong windowId) const
{
    if (m_toplevels && windowId != 0) {
        m_toplevels->minimizeWindow(windowId);
    }
}

void AppModel::closeWindow(qulonglong windowId) const
{
    if (m_toplevels && windowId != 0) {
        m_toplevels->closeWindow(windowId);
    }
}
