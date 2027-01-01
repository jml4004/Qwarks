#include "AppModel.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QProcess>
#include <QProcessEnvironment>
#include <QRegularExpression>
#include <QSet>
#include <QStandardPaths>
#include <QTextStream>
#include <QVariantMap>
#include <algorithm>

AppModel::AppModel(QObject *parent)
    : QAbstractListModel(parent)
{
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

int AppModel::rowCount(const QModelIndex &parent) const
{
    if (parent.isValid()) {
        return 0;
    }
    return m_filteredApps.size();
}

QVariant AppModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() < 0 || index.row() >= m_filteredApps.size()) {
        return {};
    }

    const AppEntry &app = m_filteredApps.at(index.row());
    switch (role) {
    case IdRole:
        return app.id;
    case NameRole:
        return app.name;
    case CommentRole:
        return app.comment;
    case IconRole:
        return app.icon;
    case ExecRole:
        return app.exec;
    case CategoryRole:
        return app.category;
    default:
        return {};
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
    if (m_searchQuery == query) {
        return;
    }
    m_searchQuery = query;
    emit searchQueryChanged();
    rebuildFiltered();
}

void AppModel::setSelectedCategory(const QString &category)
{
    if (m_selectedCategory == category) {
        return;
    }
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
    if (lower.contains(QStringLiteral("network")) || lower.contains(QStringLiteral("webbrowser"))) {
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
        if (!dir.exists()) {
            continue;
        }

        const QFileInfoList files = dir.entryInfoList({ QStringLiteral("*.desktop") }, QDir::Files);
        for (const QFileInfo &fi : files) {
            const QString id = fi.completeBaseName();
            if (seenIds.contains(id)) {
                continue;
            }

            QFile file(fi.absoluteFilePath());
            if (!file.open(QIODevice::ReadOnly | QIODevice::Text)) {
                continue;
            }

            bool inDesktopEntry = false;
            bool noDisplay = false;
            bool hidden = false;
            bool isApp = false;
            AppEntry entry;
            entry.id = id;

            QTextStream in(&file);
            while (!in.atEnd()) {
                const QString line = in.readLine().trimmed();
                if (line.isEmpty() || line.startsWith(QLatin1Char('#'))) {
                    continue;
                }
                if (line.startsWith(QLatin1Char('[')) && line.endsWith(QLatin1Char(']'))) {
                    inDesktopEntry = (line == QStringLiteral("[Desktop Entry]"));
                    continue;
                }
                if (!inDesktopEntry) {
                    continue;
                }

                const int eq = line.indexOf(QLatin1Char('='));
                if (eq <= 0) {
                    continue;
                }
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
                if (entry.category.isEmpty()) {
                    entry.category = QStringLiteral("Utilities");
                }
                if (entry.icon.isEmpty()) {
                    entry.icon = entry.name.left(1);
                }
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
        if (filterCategory && app.category != m_selectedCategory) {
            continue;
        }
        if (!query.isEmpty()) {
            const bool matches = app.name.toLower().contains(query)
                || app.comment.toLower().contains(query)
                || app.id.toLower().contains(query);
            if (!matches) {
                continue;
            }
        }
        m_filteredApps.append(app);
    }

    endResetModel();
}

void AppModel::buildDockApps()
{
    m_dockApps.clear();

    struct FavoriteSpec {
        QString label;
        QString fallbackIcon;
        QString fallbackExec;
        QStringList matchIds;
    };

    const QVector<FavoriteSpec> favorites = {
        { QStringLiteral("Files"), QStringLiteral("system-file-manager"), QStringLiteral("qwarks-files"),
          { QStringLiteral("qwarks-files") } },
        { QStringLiteral("Terminal"), QStringLiteral("utilities-terminal"), QStringLiteral("qwarks-terminal"),
          { QStringLiteral("qwarks-terminal") } },
        { QStringLiteral("Mail"), QStringLiteral("internet-mail"), QStringLiteral("horizon-mail"),
          { QStringLiteral("horizon-mail"), QStringLiteral("Horizon-Mail"), QStringLiteral("horizonmail"), QStringLiteral("com.horizon.mail") } },
        { QStringLiteral("Software"), QStringLiteral("system-software-install"), QStringLiteral("qwarks-store"),
          { QStringLiteral("qwarks-store") } },
        { QStringLiteral("Notes"), QStringLiteral("accessories-text-editor"), QStringLiteral("qwarks-notes"),
          { QStringLiteral("qwarks-notes"), QStringLiteral("qwarks-editor") } },
        { QStringLiteral("Photos"), QStringLiteral("image-x-generic"), QStringLiteral("qwarks-photos"),
          { QStringLiteral("qwarks-photos") } },
        { QStringLiteral("Settings"), QStringLiteral("preferences-system"), QStringLiteral("qwarks-settings"),
          { QStringLiteral("qwarks-settings") } },
        { QStringLiteral("Monitor"), QStringLiteral("utilities-system-monitor"), QStringLiteral("qwarks-monitor"),
          { QStringLiteral("qwarks-monitor") } },
    };

    for (const auto &fav : favorites) {
        QVariantMap item;
        item[QStringLiteral("name")] = fav.label;
        item[QStringLiteral("iconName")] = fav.fallbackIcon;
        item[QStringLiteral("execCmd")] = fav.fallbackExec;

        bool matched = false;
        for (const QString &candidateId : fav.matchIds) {
            auto it = std::find_if(m_allApps.cbegin(), m_allApps.cend(), [&](const AppEntry &e) {
                return e.id.compare(candidateId, Qt::CaseInsensitive) == 0;
            });
            if (it != m_allApps.cend()) {
                item[QStringLiteral("name")] = it->name;
                item[QStringLiteral("iconName")] = it->icon;
                item[QStringLiteral("execCmd")] = it->exec;
                matched = true;
                break;
            }
        }
        // Fuzzy match for Horizon Mail regardless of exact desktop ID casing/prefix
        if (!matched && fav.label == QStringLiteral("Mail")) {
            auto it = std::find_if(m_allApps.cbegin(), m_allApps.cend(), [](const AppEntry &e) {
                return e.name.contains(QStringLiteral("horizon"), Qt::CaseInsensitive)
                    || e.id.contains(QStringLiteral("horizon"), Qt::CaseInsensitive);
            });
            if (it != m_allApps.cend()) {
                item[QStringLiteral("name")] = it->name;
                item[QStringLiteral("iconName")] = it->icon;
                item[QStringLiteral("execCmd")] = it->exec;
            }
        }
        m_dockApps.append(item);
    }

    emit dockAppsChanged();
}

bool AppModel::launch(const QString &execCommand, bool inTerminal) const
{
    if (execCommand.trimmed().isEmpty()) {
        return false;
    }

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
    if (parts.isEmpty()) {
        return false;
    }
    proc.setProgram(parts.first());
    proc.setArguments(parts.mid(1));
    return proc.startDetached();
}
