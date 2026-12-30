#include <QCommandLineParser>
#include <QFileInfo>
#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>

#include "VideoBackend.h"

int main(int argc, char *argv[])
{
    QQuickStyle::setStyle(QStringLiteral("Basic"));

    QGuiApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("qwarks-videos"));
    app.setApplicationDisplayName(QStringLiteral("Qwarks Videos"));
    app.setApplicationVersion(QStringLiteral("0.1.0"));
    app.setOrganizationName(QStringLiteral("Qwarks"));

    if (QIcon::themeName().isEmpty()) {
        QIcon::setThemeName(QStringLiteral("Papirus"));
    }

    QCommandLineParser parser;
    parser.setApplicationDescription(QStringLiteral("Qwarks native Qt 6 / QML Video Player"));
    parser.addHelpOption();
    parser.addVersionOption();
    parser.addPositionalArgument(QStringLiteral("videos"),
                                 QStringLiteral("Optional video file(s) or stream URL(s)"),
                                 QStringLiteral("[videos...]"));
    parser.process(app);

    QStringList initial;
    for (const QString &arg : parser.positionalArguments()) {
        if (arg.startsWith(QStringLiteral("http://")) || arg.startsWith(QStringLiteral("https://"))) {
            initial.append(arg);
        } else {
            initial.append(QFileInfo(arg).absoluteFilePath());
        }
    }

    VideoBackend backend(initial);

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("VideoBackend"), &backend);

    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed,
                     &app, []() { QCoreApplication::exit(-1); },
                     Qt::QueuedConnection);

    engine.loadFromModule(QStringLiteral("Qwarks.Videos"), QStringLiteral("Main"));
    return app.exec();
}
