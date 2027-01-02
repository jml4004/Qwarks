#include <QCommandLineParser>
#include <QCoreApplication>
#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>

#include "AppModel.h"
#include "LayerHelper.h"
#include "LoginPreviewContext.h"
#include "NotificationManager.h"
#include "OsdManager.h"
#include "SystemBackend.h"
#include "ThemeIconProvider.h"
#include "ToplevelManager.h"

#ifdef HAVE_LAYERSHELL_QT
#include <LayerShellQt/Shell>
#endif

int main(int argc, char *argv[])
{
    // Fast headless path for `--osd <action>` triggers (e.g., from Wayfire media/brightness keys)
    QString osdAction;
    int osdStep = 5;
    for (int i = 1; i < argc; ++i) {
        const QString arg = QString::fromLocal8Bit(argv[i]);
        if (arg == QStringLiteral("--osd") && i + 1 < argc) {
            osdAction = QString::fromLocal8Bit(argv[++i]);
        } else if (arg.startsWith(QStringLiteral("--osd="))) {
            osdAction = arg.mid(6);
        } else if (arg == QStringLiteral("--step") && i + 1 < argc) {
            bool ok = false;
            const int parsed = QString::fromLocal8Bit(argv[++i]).toInt(&ok);
            if (ok) {
                osdStep = parsed;
            }
        } else if (arg.startsWith(QStringLiteral("--step="))) {
            bool ok = false;
            const int parsed = arg.mid(7).toInt(&ok);
            if (ok) {
                osdStep = parsed;
            }
        }
    }

    if (!osdAction.isEmpty()) {
        QCoreApplication cliApp(argc, argv);
        return OsdManager::dispatchCliAction(osdAction, osdStep);
    }

    bool previewMode = false;
    bool loginPreviewMode = false;
    for (int i = 1; i < argc; ++i) {
        const QString arg = QString::fromLocal8Bit(argv[i]);
        if (arg == QStringLiteral("--preview")) {
            previewMode = true;
        } else if (arg == QStringLiteral("--login-preview")) {
            loginPreviewMode = true;
            previewMode = true;
        }
    }

    // Automatically fall back to preview mode if not running under Wayland
    if (qEnvironmentVariableIsEmpty("WAYLAND_DISPLAY")) {
        previewMode = true;
    }

#ifdef HAVE_LAYERSHELL_QT
    if (!previewMode) {
        LayerShellQt::Shell::useLayerShell();
    }
#else
    previewMode = true;
#endif

    QQuickStyle::setStyle(QStringLiteral("Basic"));

    QGuiApplication app(argc, argv);
    // Clear layer-shell env var after Qt initialized it so child apps get normal window titlebars
    qunsetenv("QT_WAYLAND_SHELL_INTEGRATION");
    app.setApplicationName(QStringLiteral("qwarks-shell"));
    app.setApplicationVersion(QStringLiteral("0.1.1"));
    app.setOrganizationName(QStringLiteral("Qwarks"));

    QIcon::setThemeSearchPaths({
        QStringLiteral("/usr/share/icons"),
        QStringLiteral("/usr/local/share/icons"),
    });
    if (QIcon::themeName().isEmpty() || QIcon::themeName() == QStringLiteral("hicolor")) {
        QIcon::setThemeName(QStringLiteral("Papirus"));
    }

    QCommandLineParser parser;
    parser.setApplicationDescription(QStringLiteral("Qwarks lightweight Deepin-inspired Wayland desktop shell"));
    parser.addHelpOption();
    parser.addVersionOption();
    QCommandLineOption previewOpt(QStringLiteral("preview"),
                                  QStringLiteral("Run in interactive windowed preview mode"));
    QCommandLineOption loginPreviewOpt(QStringLiteral("login-preview"),
                                       QStringLiteral("Preview the Qwarks SDDM Qt 6 login screen interactively"));
    QCommandLineOption osdOpt(QStringLiteral("osd"),
                              QStringLiteral("Trigger an OSD action on the running shell (volume-up, volume-down, volume-mute, mic-mute, brightness-up, brightness-down)"),
                              QStringLiteral("action"));
    QCommandLineOption stepOpt(QStringLiteral("step"),
                               QStringLiteral("Percentage step for --osd volume/brightness actions (default: 5)"),
                               QStringLiteral("percent"),
                               QStringLiteral("5"));
    parser.addOption(previewOpt);
    parser.addOption(loginPreviewOpt);
    parser.addOption(osdOpt);
    parser.addOption(stepOpt);
    parser.process(app);

    if (loginPreviewMode) {
        PreviewUserModel userModel;
        PreviewSessionModel sessionModel;
        PreviewKeyboardProxy keyboardProxy;
        PreviewSddmProxy sddmProxy(&sessionModel);

        QVariantMap themeConfig;
        themeConfig[QStringLiteral("background")] = QStringLiteral("qrc:/qt/qml/Qwarks/Shell/resources/wallpaper.svg");
        themeConfig[QStringLiteral("fontFamily")] = QStringLiteral("Inter");
        themeConfig[QStringLiteral("darkMode")] = true;
        themeConfig[QStringLiteral("clockFormat")] = QStringLiteral("HH:mm");
        themeConfig[QStringLiteral("dateFormat")] = QStringLiteral("dddd, MMMM d");
        themeConfig[QStringLiteral("distroLabel")] = QStringLiteral("Qwarks 0.1.1");

        QQmlApplicationEngine loginEngine;
        loginEngine.rootContext()->setContextProperty(QStringLiteral("sddm"), &sddmProxy);
        loginEngine.rootContext()->setContextProperty(QStringLiteral("userModel"), &userModel);
        loginEngine.rootContext()->setContextProperty(QStringLiteral("sessionModel"), &sessionModel);
        loginEngine.rootContext()->setContextProperty(QStringLiteral("keyboard"), &keyboardProxy);
        loginEngine.rootContext()->setContextProperty(QStringLiteral("config"), themeConfig);

        QObject::connect(&loginEngine, &QQmlApplicationEngine::objectCreationFailed,
                         &app, []() { QCoreApplication::exit(-1); },
                         Qt::QueuedConnection);

        qInfo("Starting qwarks-shell (LoginPreviewMain) on platform '%s'",
              qPrintable(QGuiApplication::platformName()));
        loginEngine.loadFromModule(QStringLiteral("Qwarks.Shell"), QStringLiteral("LoginPreviewMain"));
        return app.exec();
    }

    ToplevelManager toplevelManager(previewMode);
    AppModel appModel;
    appModel.setToplevelManager(&toplevelManager);
    SystemBackend systemBackend(previewMode);
    LayerHelper layerHelper(previewMode);
    NotificationManager notificationManager;
    notificationManager.registerDBusService();
    OsdManager osdManager(&systemBackend);
    osdManager.registerDBusService();

    QObject::connect(&systemBackend, &SystemBackend::doNotDisturbChanged,
                     &notificationManager, [&]() {
        notificationManager.setDoNotDisturb(systemBackend.doNotDisturb());
    });

    QQmlApplicationEngine engine;
    engine.addImageProvider(QStringLiteral("theme"), new ThemeIconProvider());
    engine.rootContext()->setContextProperty(QStringLiteral("AppModel"), &appModel);
    engine.rootContext()->setContextProperty(QStringLiteral("SystemBackend"), &systemBackend);
    engine.rootContext()->setContextProperty(QStringLiteral("LayerHelper"), &layerHelper);
    engine.rootContext()->setContextProperty(QStringLiteral("NotificationManager"), &notificationManager);
    engine.rootContext()->setContextProperty(QStringLiteral("OsdManager"), &osdManager);

    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed,
                     &app, []() { QCoreApplication::exit(-1); },
                     Qt::QueuedConnection);

    const QString entryComponent = previewMode
        ? QStringLiteral("PreviewMain")
        : QStringLiteral("LiveMain");
    qInfo("Starting qwarks-shell (%s) on platform '%s'",
          qPrintable(entryComponent),
          qPrintable(QGuiApplication::platformName()));
    engine.loadFromModule(QStringLiteral("Qwarks.Shell"), entryComponent);

    return app.exec();
}
