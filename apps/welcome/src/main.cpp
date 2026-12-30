#include "WelcomeBackend.h"

#include <QCommandLineParser>
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    app.setOrganizationName(QStringLiteral("Qwarks"));
    app.setApplicationName(QStringLiteral("Welcome to Qwarks"));
    app.setApplicationVersion(QStringLiteral("0.1.0"));
    app.setDesktopFileName(QStringLiteral("qwarks-welcome"));

    QQuickStyle::setStyle(QStringLiteral("Basic"));

    QCommandLineParser parser;
    parser.setApplicationDescription(QStringLiteral("Qwarks First-Run Welcome & App Installer"));
    parser.addHelpOption();
    parser.addVersionOption();
    QCommandLineOption autostartOpt(QStringLiteral("autostart"),
                                    QStringLiteral("Only launch if 'Show on startup' is enabled"));
    parser.addOption(autostartOpt);
    parser.process(app);

    if (parser.isSet(autostartOpt) && !WelcomeBackend::shouldAutostart()) {
        return 0;
    }

    WelcomeBackend backend;

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("welcomeBackend"), &backend);
    engine.load(QUrl(QStringLiteral("qrc:/qt/qml/QwarksWelcome/qml/Main.qml")));
    if (engine.rootObjects().isEmpty()) {
        return -1;
    }

    return app.exec();
}
