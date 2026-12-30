#include "WelcomeBackend.h"

#include <QClipboard>
#include <QCoreApplication>
#include <QDir>
#include <QFileInfo>
#include <QGuiApplication>
#include <QSettings>
#include <QStandardPaths>

WelcomeBackend::WelcomeBackend(QObject *parent)
    : QObject(parent)
{
    QSettings s(QStringLiteral("Qwarks"), QStringLiteral("Welcome"));
    m_showOnStartup = s.value(QStringLiteral("showOnStartup"), true).toBool();
    m_darkMode = s.value(QStringLiteral("darkMode"), false).toBool();

    m_categories = {
        QStringLiteral("Browsers"),
        QStringLiteral("Office & Docs"),
        QStringLiteral("Communication"),
        QStringLiteral("Creative & Media"),
        QStringLiteral("Dev & Gaming")
    };

    buildCatalog();
    // Pre-select a smart starter pair so the user sees immediate value
    m_selectedIds.insert(QStringLiteral("firefox-esr"));
    m_selectedIds.insert(QStringLiteral("libreoffice"));

    rebuildModels();
    detectInstalledPackages();
}

WelcomeBackend::~WelcomeBackend()
{
    if (m_installProc && m_installProc->state() != QProcess::NotRunning) {
        m_installProc->terminate();
        if (!m_installProc->waitForFinished(1000)) {
            m_installProc->kill();
        }
    }
}

bool WelcomeBackend::shouldAutostart()
{
    QSettings s(QStringLiteral("Qwarks"), QStringLiteral("Welcome"));
    return s.value(QStringLiteral("showOnStartup"), true).toBool();
}

void WelcomeBackend::buildCatalog()
{
    m_catalog = {
        // ── Browsers ────────────────────────────────────────────────────────
        { QStringLiteral("firefox-esr"), QStringLiteral("Firefox ESR"), QStringLiteral("Browsers"),
          QStringLiteral("APT"), QStringLiteral("firefox-esr"), QStringLiteral("firefox-esr"),
          QStringLiteral("FF"), QStringLiteral("#FF7139"),
          QStringLiteral("Privacy-first open-source browser with strong Debian Testing security updates."), true },

        { QStringLiteral("chromium"), QStringLiteral("Chromium"), QStringLiteral("Browsers"),
          QStringLiteral("APT"), QStringLiteral("chromium"), QStringLiteral("chromium"),
          QStringLiteral("CR"), QStringLiteral("#4285F4"),
          QStringLiteral("Fast open-source browser with full modern web app & DevTools compatibility."), false },

        { QStringLiteral("falkon"), QStringLiteral("Falkon"), QStringLiteral("Browsers"),
          QStringLiteral("APT"), QStringLiteral("falkon"), QStringLiteral("falkon"),
          QStringLiteral("FK"), QStringLiteral("#0EA5E9"),
          QStringLiteral("Ultra-lightweight native Qt browser with built-in ad blocker."), false },

        { QStringLiteral("brave"), QStringLiteral("Brave Browser"), QStringLiteral("Browsers"),
          QStringLiteral("Flatpak"), QStringLiteral("com.brave.Browser"), QStringLiteral("com.brave.Browser"),
          QStringLiteral("BR"), QStringLiteral("#FB542B"),
          QStringLiteral("Chromium-based browser with aggressive built-in tracker & ad blocking."), false },

        { QStringLiteral("zen"), QStringLiteral("Zen Browser"), QStringLiteral("Browsers"),
          QStringLiteral("Flatpak"), QStringLiteral("app.zen_browser.zen"), QStringLiteral("app.zen_browser.zen"),
          QStringLiteral("ZN"), QStringLiteral("#6366F1"),
          QStringLiteral("Calm, Firefox-based browser with vertical tabs and split workspaces."), false },

        // ── Office & Docs ───────────────────────────────────────────────────
        { QStringLiteral("libreoffice"), QStringLiteral("LibreOffice"), QStringLiteral("Office & Docs"),
          QStringLiteral("APT"), QStringLiteral("libreoffice"), QStringLiteral("libreoffice"),
          QStringLiteral("LO"), QStringLiteral("#18A303"),
          QStringLiteral("Complete office suite: Writer, Calc, Impress, and Draw with DOCX/XLSX support."), true },

        { QStringLiteral("onlyoffice"), QStringLiteral("ONLYOFFICE"), QStringLiteral("Office & Docs"),
          QStringLiteral("Flatpak"), QStringLiteral("org.onlyoffice.desktopeditors"), QStringLiteral("org.onlyoffice.desktopeditors"),
          QStringLiteral("OO"), QStringLiteral("#FF6F3D"),
          QStringLiteral("Modern tabbed office suite focused on high Microsoft Office format fidelity."), false },

        { QStringLiteral("calligra"), QStringLiteral("Calligra Suite"), QStringLiteral("Office & Docs"),
          QStringLiteral("APT"), QStringLiteral("calligra"), QStringLiteral("calligra"),
          QStringLiteral("CG"), QStringLiteral("#0081FF"),
          QStringLiteral("Lightweight native Qt office suite designed to blend smoothly with Qwarks."), false },

        { QStringLiteral("okular"), QStringLiteral("Okular PDF"), QStringLiteral("Office & Docs"),
          QStringLiteral("APT"), QStringLiteral("okular"), QStringLiteral("okular"),
          QStringLiteral("OK"), QStringLiteral("#2563EB"),
          QStringLiteral("Fast native Qt viewer and annotator for PDF, EPUB, DjVu, and Markdown."), false },

        { QStringLiteral("thunderbird"), QStringLiteral("Thunderbird"), QStringLiteral("Office & Docs"),
          QStringLiteral("APT"), QStringLiteral("thunderbird"), QStringLiteral("thunderbird"),
          QStringLiteral("TB"), QStringLiteral("#0A84FF"),
          QStringLiteral("Full-featured open-source email, calendar, contacts, and RSS client."), false },

        // ── Communication ───────────────────────────────────────────────────
        { QStringLiteral("telegram"), QStringLiteral("Telegram Desktop"), QStringLiteral("Communication"),
          QStringLiteral("APT"), QStringLiteral("telegram-desktop"), QStringLiteral("telegram-desktop"),
          QStringLiteral("TG"), QStringLiteral("#26A5E4"),
          QStringLiteral("Fast native Qt desktop messaging client with cloud sync."), false },

        { QStringLiteral("discord"), QStringLiteral("Discord"), QStringLiteral("Communication"),
          QStringLiteral("Flatpak"), QStringLiteral("com.discordapp.Discord"), QStringLiteral("com.discordapp.Discord"),
          QStringLiteral("DC"), QStringLiteral("#5865F2"),
          QStringLiteral("Voice, video, and community chat for teams and gaming."), false },

        { QStringLiteral("element"), QStringLiteral("Element (Matrix)"), QStringLiteral("Communication"),
          QStringLiteral("Flatpak"), QStringLiteral("im.riot.Riot"), QStringLiteral("im.riot.Riot"),
          QStringLiteral("EL"), QStringLiteral("#0DBD8B"),
          QStringLiteral("End-to-end encrypted decentralized chat built on the Matrix protocol."), false },

        { QStringLiteral("signal"), QStringLiteral("Signal Desktop"), QStringLiteral("Communication"),
          QStringLiteral("Flatpak"), QStringLiteral("org.signal.Signal"), QStringLiteral("org.signal.Signal"),
          QStringLiteral("SG"), QStringLiteral("#3A76F0"),
          QStringLiteral("Private, end-to-end encrypted messenger synced with your phone."), false },

        // ── Creative & Media ────────────────────────────────────────────────
        { QStringLiteral("gimp"), QStringLiteral("GIMP"), QStringLiteral("Creative & Media"),
          QStringLiteral("APT"), QStringLiteral("gimp"), QStringLiteral("gimp"),
          QStringLiteral("GP"), QStringLiteral("#7C5CFF"),
          QStringLiteral("Advanced photo retouching, compositing, and raster image studio."), false },

        { QStringLiteral("krita"), QStringLiteral("Krita"), QStringLiteral("Creative & Media"),
          QStringLiteral("APT"), QStringLiteral("krita"), QStringLiteral("krita"),
          QStringLiteral("KR"), QStringLiteral("#EC4899"),
          QStringLiteral("Native Qt digital painting, concept art, and illustration studio."), false },

        { QStringLiteral("inkscape"), QStringLiteral("Inkscape"), QStringLiteral("Creative & Media"),
          QStringLiteral("APT"), QStringLiteral("inkscape"), QStringLiteral("inkscape"),
          QStringLiteral("IK"), QStringLiteral("#334155"),
          QStringLiteral("Precision SVG vector graphics, icons, and print layout editor."), false },

        { QStringLiteral("obs-studio"), QStringLiteral("OBS Studio"), QStringLiteral("Creative & Media"),
          QStringLiteral("APT"), QStringLiteral("obs-studio"), QStringLiteral("obs-studio"),
          QStringLiteral("OB"), QStringLiteral("#1E293B"),
          QStringLiteral("Professional live streaming and multi-scene video recording."), false },

        { QStringLiteral("blender"), QStringLiteral("Blender"), QStringLiteral("Creative & Media"),
          QStringLiteral("APT"), QStringLiteral("blender"), QStringLiteral("blender"),
          QStringLiteral("BL"), QStringLiteral("#EA7600"),
          QStringLiteral("Complete 3D modeling, animation, VFX, and rendering suite."), false },

        { QStringLiteral("vlc"), QStringLiteral("VLC Media Player"), QStringLiteral("Creative & Media"),
          QStringLiteral("APT"), QStringLiteral("vlc"), QStringLiteral("vlc"),
          QStringLiteral("VL"), QStringLiteral("#FF8800"),
          QStringLiteral("Classic cross-platform media player supporting nearly every codec."), false },

        // ── Dev & Gaming ────────────────────────────────────────────────────
        { QStringLiteral("dev-essentials"), QStringLiteral("Git & Build Tools"), QStringLiteral("Dev & Gaming"),
          QStringLiteral("APT"), QStringLiteral("git build-essential"), QStringLiteral("git"),
          QStringLiteral("GT"), QStringLiteral("#F05032"),
          QStringLiteral("Git version control plus GCC/G++/Make essential compiler toolchain."), false },

        { QStringLiteral("neovim"), QStringLiteral("Neovim"), QStringLiteral("Dev & Gaming"),
          QStringLiteral("APT"), QStringLiteral("neovim"), QStringLiteral("neovim"),
          QStringLiteral("NV"), QStringLiteral("#57A143"),
          QStringLiteral("Modern, extensible Vim-based terminal editor with Lua plugins."), false },

        { QStringLiteral("vscodium"), QStringLiteral("VSCodium"), QStringLiteral("Dev & Gaming"),
          QStringLiteral("Flatpak"), QStringLiteral("com.vscodium.codium"), QStringLiteral("com.vscodium.codium"),
          QStringLiteral("VC"), QStringLiteral("#2F80ED"),
          QStringLiteral("Telemetry-free community build of VS Code for full-stack development."), false },

        { QStringLiteral("steam"), QStringLiteral("Steam"), QStringLiteral("Dev & Gaming"),
          QStringLiteral("APT"), QStringLiteral("steam-installer"), QStringLiteral("steam-installer"),
          QStringLiteral("ST"), QStringLiteral("#1B2838"),
          QStringLiteral("PC gaming storefront with Proton compatibility for Windows games."), false },

        { QStringLiteral("lutris"), QStringLiteral("Lutris"), QStringLiteral("Dev & Gaming"),
          QStringLiteral("APT"), QStringLiteral("lutris"), QStringLiteral("lutris"),
          QStringLiteral("LT"), QStringLiteral("#F59E0B"),
          QStringLiteral("Open gaming platform uniting GOG, Epic, Wine, and retro emulators."), false },
    };
}

void WelcomeBackend::detectInstalledPackages()
{
    auto *dpkgProc = new QProcess(this);
    connect(dpkgProc, qOverload<int, QProcess::ExitStatus>(&QProcess::finished),
            this, [this, dpkgProc](int code, QProcess::ExitStatus) {
                if (code == 0) {
                    m_installedApt.clear();
                    const QString out = QString::fromUtf8(dpkgProc->readAllStandardOutput());
                    for (const QString &line : out.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
                        const QStringList parts = line.split(QLatin1Char('\t'));
                        if (parts.size() >= 2 && parts.at(1).contains(QStringLiteral("installed"))) {
                            m_installedApt.insert(parts.at(0).trimmed());
                        }
                    }
                    // Auto-deselect already installed items from the default pre-selection
                    for (const AppItem &item : m_catalog) {
                        if (item.source == QLatin1String("APT") && m_installedApt.contains(item.checkPkg)) {
                            m_selectedIds.remove(item.id);
                        }
                    }
                    rebuildModels();
                }
                dpkgProc->deleteLater();
            });
    dpkgProc->start(QStringLiteral("dpkg-query"), { QStringLiteral("-W"), QStringLiteral("-f=${Package}\t${Status}\n") });

    if (!QStandardPaths::findExecutable(QStringLiteral("flatpak")).isEmpty()) {
        auto *fpProc = new QProcess(this);
        connect(fpProc, qOverload<int, QProcess::ExitStatus>(&QProcess::finished),
                this, [this, fpProc](int code, QProcess::ExitStatus) {
                    if (code == 0) {
                        m_installedFlatpak.clear();
                        const QString out = QString::fromUtf8(fpProc->readAllStandardOutput());
                        for (const QString &line : out.split(QLatin1Char('\n'), Qt::SkipEmptyParts)) {
                            m_installedFlatpak.insert(line.trimmed());
                        }
                        rebuildModels();
                    }
                    fpProc->deleteLater();
                });
        fpProc->start(QStringLiteral("flatpak"), { QStringLiteral("list"), QStringLiteral("--app"), QStringLiteral("--columns=application") });
    }
}

void WelcomeBackend::setActiveCategory(const QString &cat)
{
    if (m_activeCategory == cat)
        return;
    m_activeCategory = cat;
    emit activeCategoryChanged();
    rebuildModels();
}

void WelcomeBackend::setShowOnStartup(bool v)
{
    if (m_showOnStartup == v)
        return;
    m_showOnStartup = v;
    QSettings s(QStringLiteral("Qwarks"), QStringLiteral("Welcome"));
    s.setValue(QStringLiteral("showOnStartup"), v);
    emit showOnStartupChanged();
}

void WelcomeBackend::setDarkMode(bool v)
{
    if (m_darkMode == v)
        return;
    m_darkMode = v;
    QSettings s(QStringLiteral("Qwarks"), QStringLiteral("Welcome"));
    s.setValue(QStringLiteral("darkMode"), v);
    emit darkModeChanged();
}

void WelcomeBackend::toggleApp(const QString &id)
{
    if (m_installing)
        return;
    if (m_selectedIds.contains(id)) {
        m_selectedIds.remove(id);
    } else {
        m_selectedIds.insert(id);
    }
    rebuildModels();
}

void WelcomeBackend::applyPreset(const QString &presetName)
{
    if (m_installing)
        return;
    m_selectedIds.clear();
    if (presetName == QLatin1String("Home Essentials")) {
        m_selectedIds = { QStringLiteral("firefox-esr"), QStringLiteral("libreoffice"),
                          QStringLiteral("okular"), QStringLiteral("vlc") };
    } else if (presetName == QLatin1String("Office & Work")) {
        m_selectedIds = { QStringLiteral("firefox-esr"), QStringLiteral("libreoffice"),
                          QStringLiteral("thunderbird"), QStringLiteral("okular"),
                          QStringLiteral("telegram") };
    } else if (presetName == QLatin1String("Creator Studio")) {
        m_selectedIds = { QStringLiteral("firefox-esr"), QStringLiteral("gimp"),
                          QStringLiteral("krita"), QStringLiteral("inkscape"),
                          QStringLiteral("obs-studio"), QStringLiteral("vlc") };
    } else if (presetName == QLatin1String("Developer")) {
        m_selectedIds = { QStringLiteral("chromium"), QStringLiteral("dev-essentials"),
                          QStringLiteral("neovim"), QStringLiteral("vscodium") };
    }
    rebuildModels();
}

void WelcomeBackend::clearSelection()
{
    if (m_installing)
        return;
    m_selectedIds.clear();
    rebuildModels();
}

void WelcomeBackend::rebuildModels()
{
    QVariantList vis;
    QVariantList sel;

    for (const AppItem &item : m_catalog) {
        const bool isInstalled = (item.source == QLatin1String("APT"))
                                     ? m_installedApt.contains(item.checkPkg)
                                     : m_installedFlatpak.contains(item.checkPkg);
        const bool isSelected = m_selectedIds.contains(item.id);

        QVariantMap m;
        m.insert(QStringLiteral("id"), item.id);
        m.insert(QStringLiteral("name"), item.name);
        m.insert(QStringLiteral("category"), item.category);
        m.insert(QStringLiteral("source"), item.source);
        m.insert(QStringLiteral("packageSpec"), item.packageSpec);
        m.insert(QStringLiteral("badge"), item.badge);
        m.insert(QStringLiteral("color"), item.color);
        m.insert(QStringLiteral("description"), item.description);
        m.insert(QStringLiteral("recommended"), item.recommended);
        m.insert(QStringLiteral("installed"), isInstalled);
        m.insert(QStringLiteral("selected"), isSelected);

        if (item.category == m_activeCategory) {
            vis.append(m);
        }
        if (isSelected) {
            sel.append(m);
        }
    }

    m_visibleApps = vis;
    m_selectedApps = sel;
    emit catalogChanged();
    emit selectionChanged();
}

QString WelcomeBackend::buildInstallShellScript() const
{
    QStringList aptPkgs;
    QStringList fpIds;

    for (const AppItem &item : m_catalog) {
        if (!m_selectedIds.contains(item.id))
            continue;
        if (item.source == QLatin1String("APT")) {
            aptPkgs << item.packageSpec;
        } else {
            fpIds << item.packageSpec;
        }
    }

    if (aptPkgs.isEmpty() && fpIds.isEmpty()) {
        return {};
    }

    QStringList steps;
    const bool needFlatpakPkg = !fpIds.isEmpty() && QStandardPaths::findExecutable(QStringLiteral("flatpak")).isEmpty();
    if (needFlatpakPkg && !aptPkgs.contains(QStringLiteral("flatpak"))) {
        aptPkgs << QStringLiteral("flatpak");
    }

    if (!aptPkgs.isEmpty()) {
        steps << QStringLiteral("apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y ") + aptPkgs.join(QLatin1Char(' '));
    }
    if (!fpIds.isEmpty()) {
        steps << QStringLiteral("flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo");
        steps << QStringLiteral("flatpak install -y flathub ") + fpIds.join(QLatin1Char(' '));
    }

    return steps.join(QStringLiteral(" && "));
}

QString WelcomeBackend::installCommandPreview() const
{
    const QString script = buildInstallShellScript();
    if (script.isEmpty()) {
        return QStringLiteral("# No apps selected yet");
    }
    return QStringLiteral("sudo sh -c '") + script + QStringLiteral("'");
}

void WelcomeBackend::startInstall()
{
    if (m_installing || m_selectedIds.isEmpty())
        return;

    const QString script = buildInstallShellScript();
    if (script.isEmpty())
        return;

    m_installing = true;
    m_installFinished = false;
    m_installSuccess = false;
    m_installLog.clear();
    m_installStatus = QStringLiteral("Installing %1 selected app(s)...").arg(m_selectedIds.size());
    emit installStateChanged();
    emit installLogChanged();

    appendLog(QStringLiteral("$ ") + installCommandPreview() + QStringLiteral("\n\n"));

    if (m_installProc) {
        m_installProc->deleteLater();
    }
    m_installProc = new QProcess(this);
    m_installProc->setProcessChannelMode(QProcess::MergedChannels);

    connect(m_installProc, &QProcess::readyReadStandardOutput, this, [this]() {
        appendLog(QString::fromUtf8(m_installProc->readAllStandardOutput()));
    });

    connect(m_installProc, qOverload<int, QProcess::ExitStatus>(&QProcess::finished),
            this, [this](int code, QProcess::ExitStatus status) {
                m_installing = false;
                m_installFinished = true;
                m_installSuccess = (status == QProcess::NormalExit && code == 0);
                if (m_installSuccess) {
                    m_installStatus = QStringLiteral("All selected apps installed cleanly!");
                    appendLog(QStringLiteral("\n✓ Installation complete.\n"));
                    detectInstalledPackages();
                } else {
                    m_installStatus = QStringLiteral("Installation ended with exit code %1 (you can also copy the command for Qwarks Terminal)").arg(code);
                    appendLog(QStringLiteral("\n✕ Process exited with code %1.\n").arg(code));
                }
                emit installStateChanged();
            });

    const QString pkexec = QStandardPaths::findExecutable(QStringLiteral("pkexec"));
    if (!pkexec.isEmpty()) {
        m_installProc->start(pkexec, { QStringLiteral("sh"), QStringLiteral("-c"), script });
    } else {
        m_installProc->start(QStringLiteral("sudo"), { QStringLiteral("-n"), QStringLiteral("sh"), QStringLiteral("-c"), script });
    }
}

void WelcomeBackend::cancelInstall()
{
    if (!m_installing || !m_installProc)
        return;
    m_installProc->terminate();
    appendLog(QStringLiteral("\nCancelling installation...\n"));
}

void WelcomeBackend::copyInstallCommand()
{
    if (QClipboard *cb = QGuiApplication::clipboard()) {
        cb->setText(installCommandPreview());
        m_installStatus = QStringLiteral("Install command copied to clipboard!");
        emit installStateChanged();
    }
}

void WelcomeBackend::launchQwarksApp(const QString &binaryName)
{
    const QString shortName = binaryName.startsWith(QStringLiteral("qwarks-"))
                                  ? binaryName.mid(7)
                                  : binaryName;
    const QDir appDir(QCoreApplication::applicationDirPath());
    const QString devCandidate = QDir::cleanPath(
        appDir.absoluteFilePath(QStringLiteral("../../%1/build/%2").arg(shortName, binaryName)));
    if (QFileInfo::exists(devCandidate) && QFileInfo(devCandidate).isExecutable()) {
        QProcess::startDetached(devCandidate, {});
        return;
    }
    const QString sysBin = QStandardPaths::findExecutable(binaryName);
    if (!sysBin.isEmpty()) {
        QProcess::startDetached(sysBin, {});
    }
}

void WelcomeBackend::appendLog(const QString &chunk)
{
    m_installLog += chunk;
    if (m_installLog.size() > 32000) {
        m_installLog = m_installLog.right(28000);
    }
    emit installLogChanged();
}
