#include "StoreBackend.h"

#include <QProcess>
#include <QStandardPaths>
#include <QVariantMap>

StoreBackend::StoreBackend(QObject *parent)
    : QObject(parent)
{
    m_hasFlatpak = !QStandardPaths::findExecutable(QStringLiteral("flatpak")).isEmpty();
    buildFeaturedCatalog();
    refreshInstalledStatus();
    checkUpdates();
}

void StoreBackend::buildFeaturedCatalog()
{
    struct AppSpec {
        const char *name;
        const char *pkg;
        const char *cat;
        const char *desc;
        const char *badge;
        const char *color;
    };

    static const AppSpec specs[] = {
        { "Firefox ESR",     "firefox-esr",    "Internet",     "Fast, privacy-respecting open-source web browser",       "FF", "#FF7139" },
        { "Chromium",        "chromium",       "Internet",     "Open-source browser powering the modern web",              "CR", "#4285F4" },
        { "LibreOffice",     "libreoffice",    "Productivity", "Complete office suite: Writer, Calc, and Impress",         "LO", "#18A303" },
        { "Thunderbird",     "thunderbird",    "Internet",     "Open-source email, calendar, and RSS client",              "TB", "#0A84FF" },
        { "GIMP",            "gimp",           "Creative",     "Professional raster image editor and retouching studio",   "GP", "#7C5CFF" },
        { "Inkscape",        "inkscape",       "Creative",     "Precision SVG vector illustration and UI design",          "IK", "#1F2937" },
        { "Blender",         "blender",        "Creative",     "3D modeling, sculpting, animation, and rendering suite",   "BL", "#EA7600" },
        { "OBS Studio",      "obs-studio",     "Creative",     "Live streaming and high-performance screen recording",     "OB", "#302E31" },
        { "Audacity",        "audacity",       "Creative",     "Multi-track audio editor and waveform recorder",           "AU", "#0066CC" },
        { "VLC Media Player","vlc",            "Media",        "Plays virtually every audio and video codec",              "VL", "#FF8800" },
        { "Git",             "git",            "Development",  "Distributed version control for software projects",        "GT", "#F05032" },
        { "Neovim",          "neovim",         "Development",  "Hyperextensible Vim-based terminal code editor",           "NV", "#57A143" },
        { "htop",            "htop",           "Utilities",    "Interactive terminal system and process viewer",           "HT", "#0EA5E9" },
        { "GParted",         "gparted",        "Utilities",    "Visual disk partition editor and filesystem tool",         "GD", "#EC4899" },
    };

    m_featuredApps.clear();
    for (const auto &s : specs) {
        QVariantMap item;
        item[QStringLiteral("name")] = QString::fromUtf8(s.name);
        item[QStringLiteral("pkg")] = QString::fromUtf8(s.pkg);
        item[QStringLiteral("category")] = QString::fromUtf8(s.cat);
        item[QStringLiteral("description")] = QString::fromUtf8(s.desc);
        item[QStringLiteral("badge")] = QString::fromUtf8(s.badge);
        item[QStringLiteral("color")] = QString::fromUtf8(s.color);
        item[QStringLiteral("installed")] = m_installedSet.contains(QString::fromUtf8(s.pkg));
        m_featuredApps.append(item);
    }
    emit catalogChanged();
}

void StoreBackend::refreshInstalledStatus()
{
    auto *proc = new QProcess(this);
    connect(proc, QOverload<int, QProcess::ExitStatus>::of(&QProcess::finished),
            this, [this, proc](int code, QProcess::ExitStatus) {
        if (code == 0) {
            m_installedSet.clear();
            m_installedPackages.clear();
            const QString out = QString::fromUtf8(proc->readAllStandardOutput());
            for (const QString &line : out.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
                const QStringList p = line.split(QLatin1Char('\t'));
                if (p.size() < 3) continue;
                const QString pkg = p.at(0);
                m_installedSet.insert(pkg);
                if (m_installedPackages.size() < 250) {
                    QVariantMap row;
                    row[QStringLiteral("pkg")] = pkg;
                    row[QStringLiteral("version")] = p.at(1);
                    row[QStringLiteral("description")] = p.at(2);
                    row[QStringLiteral("installed")] = true;
                    m_installedPackages.append(row);
                }
            }
            buildFeaturedCatalog();
            emit installedChanged();
        }
        proc->deleteLater();
    });
    proc->start(QStringLiteral("dpkg-query"), { QStringLiteral("-W"), QStringLiteral("-f=${Package}\t${Version}\t${binary:Summary}\n") });
}

void StoreBackend::searchApt(const QString &query)
{
    const QString q = query.trimmed();
    if (q.isEmpty()) {
        m_searchResults.clear();
        emit searchChanged();
        return;
    }

    m_searching = true;
    emit searchChanged();

    auto *proc = new QProcess(this);
    connect(proc, QOverload<int, QProcess::ExitStatus>::of(&QProcess::finished),
            this, [this, proc](int code, QProcess::ExitStatus) {
        m_searching = false;
        m_searchResults.clear();
        if (code == 0) {
            const QString out = QString::fromUtf8(proc->readAllStandardOutput());
            int count = 0;
            for (const QString &line : out.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
                const int sep = line.indexOf(QStringLiteral(" - "));
                if (sep <= 0) continue;
                const QString pkg = line.left(sep).trimmed();
                const QString desc = line.mid(sep + 3).trimmed();
                QVariantMap row;
                row[QStringLiteral("pkg")] = pkg;
                row[QStringLiteral("description")] = desc;
                row[QStringLiteral("installed")] = m_installedSet.contains(pkg);
                m_searchResults.append(row);
                if (++count >= 80) break;
            }
        }
        proc->deleteLater();
        emit searchChanged();
    });
    proc->start(QStringLiteral("apt-cache"), { QStringLiteral("search"), q });
}

void StoreBackend::checkUpdates()
{
    m_checkingUpdates = true;
    emit updatesChanged();

    auto *proc = new QProcess(this);
    connect(proc, QOverload<int, QProcess::ExitStatus>::of(&QProcess::finished),
            this, [this, proc](int code, QProcess::ExitStatus) {
        m_checkingUpdates = false;
        m_pendingUpdates.clear();
        if (code == 0) {
            const QString out = QString::fromUtf8(proc->readAllStandardOutput());
            for (const QString &line : out.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
                if (line.startsWith(QStringLiteral("Listing"))) continue;
                const int slash = line.indexOf(QLatin1Char('/'));
                if (slash <= 0) continue;
                const QString pkg = line.left(slash);
                const QString rest = line.mid(slash + 1);
                QVariantMap u;
                u[QStringLiteral("pkg")] = pkg;
                u[QStringLiteral("detail")] = rest;
                m_pendingUpdates.append(u);
            }
        }
        proc->deleteLater();
        emit updatesChanged();
    });
    proc->start(QStringLiteral("apt"), { QStringLiteral("list"), QStringLiteral("--upgradable") });
}

void StoreBackend::installPackage(const QString &pkgName)
{
    if (pkgName.trimmed().isEmpty()) return;
    runPrivilegedApt(QStringLiteral("Installing %1").arg(pkgName),
                     { QStringLiteral("install"), QStringLiteral("-y"), pkgName.trimmed() });
}

void StoreBackend::removePackage(const QString &pkgName)
{
    if (pkgName.trimmed().isEmpty()) return;
    runPrivilegedApt(QStringLiteral("Removing %1").arg(pkgName),
                     { QStringLiteral("remove"), QStringLiteral("-y"), pkgName.trimmed() });
}

void StoreBackend::upgradeSystem()
{
    runPrivilegedApt(QStringLiteral("Upgrading Debian Testing packages"),
                     { QStringLiteral("upgrade"), QStringLiteral("-y") });
}

void StoreBackend::clearTaskLog()
{
    m_taskLog.clear();
    m_taskLabel.clear();
    emit taskChanged();
}

void StoreBackend::runPrivilegedApt(const QString &label, const QStringList &aptArgs)
{
    if (m_taskRunning) {
        emit statusToast(QStringLiteral("Another package operation is already running"), true);
        return;
    }

    const QString elevator = !QStandardPaths::findExecutable(QStringLiteral("pkexec")).isEmpty()
        ? QStringLiteral("pkexec")
        : QStringLiteral("sudo");

    m_taskRunning = true;
    m_taskLabel = label;
    m_taskLog = QStringLiteral("$ %1 apt-get %2\n").arg(elevator, aptArgs.join(QLatin1Char(' ')));
    emit taskChanged();

    auto *proc = new QProcess(this);
    proc->setProcessChannelMode(QProcess::MergedChannels);
    connect(proc, &QProcess::readyReadStandardOutput, this, [this, proc]() {
        m_taskLog += QString::fromUtf8(proc->readAllStandardOutput());
        emit taskChanged();
    });
    connect(proc, QOverload<int, QProcess::ExitStatus>::of(&QProcess::finished),
            this, [this, proc, label](int code, QProcess::ExitStatus) {
        m_taskRunning = false;
        m_taskLog += (code == 0)
            ? QStringLiteral("\n✓ Completed successfully.\n")
            : QStringLiteral("\n✕ Exited with code %1.\n").arg(code);
        emit taskChanged();
        emit statusToast(code == 0 ? (label + QStringLiteral(" complete")) : (label + QStringLiteral(" failed")), code != 0);
        proc->deleteLater();
        refreshInstalledStatus();
        checkUpdates();
    });

    QStringList args;
    if (elevator == QStringLiteral("sudo")) {
        args << QStringLiteral("-n");
    }
    args << QStringLiteral("apt-get") << aptArgs;
    proc->start(elevator, args);
}
