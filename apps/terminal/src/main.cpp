#include <QCommandLineParser>
#include <QDir>
#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>

#include "TerminalView.h"

int main(int argc, char *argv[])
{
    QQuickStyle::setStyle(QStringLiteral("Basic"));

    QGuiApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("qwarks-terminal"));
    app.setApplicationDisplayName(QStringLiteral("Qwarks Terminal"));
    app.setApplicationVersion(QStringLiteral("0.1.0"));
    app.setOrganizationName(QStringLiteral("Qwarks"));

    if (QIcon::themeName().isEmpty()) {
        QIcon::setThemeName(QStringLiteral("Papirus"));
    }

    QCommandLineParser parser;
    parser.setApplicationDescription(QStringLiteral("Qwarks native Qt 6 / QML Wayland Terminal"));
    parser.addHelpOption();
    parser.addVersionOption();
    QCommandLineOption dirOpt({ QStringLiteral("d"), QStringLiteral("workdir") },
                              QStringLiteral("Initial working directory"),
                              QStringLiteral("path"));
    parser.addOption(dirOpt);
    parser.process(app);

    const QString startDir = parser.isSet(dirOpt) ? parser.value(dirOpt) : QDir::currentPath();

    qmlRegisterType<TerminalView>("Qwarks.Terminal", 1, 0, "TerminalView");

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("InitialWorkingDir"), startDir);

    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed,
                     &app, []() { QCoreApplication::exit(-1); },
                     Qt::QueuedConnection);

    engine.loadFromModule(QStringLiteral("Qwarks.Terminal"), QStringLiteral("Main"));
    return app.exec();
}
