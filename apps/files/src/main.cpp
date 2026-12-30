#include <QCommandLineParser>
#include <QDir>
#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>

#include "FileIconProvider.h"
#include "FileSystemModel.h"

int main(int argc, char *argv[])
{
    QQuickStyle::setStyle(QStringLiteral("Basic"));

    QGuiApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("qwarks-files"));
    app.setApplicationDisplayName(QStringLiteral("Qwarks Files"));
    app.setApplicationVersion(QStringLiteral("0.1.0"));
    app.setOrganizationName(QStringLiteral("Qwarks"));

    if (QIcon::themeName().isEmpty()) {
        QIcon::setThemeName(QStringLiteral("Papirus"));
    }

    QCommandLineParser parser;
    parser.setApplicationDescription(QStringLiteral("Qwarks native Qt 6 / QML File Explorer"));
    parser.addHelpOption();
    parser.addVersionOption();
    parser.addPositionalArgument(QStringLiteral("path"),
                                 QStringLiteral("Initial directory to open (defaults to Home)"));
    parser.process(app);

    const QStringList args = parser.positionalArguments();
    const QString startDir = args.isEmpty() ? QDir::homePath() : args.first();

    FileSystemModel fileModel;
    if (!fileModel.navigateTo(startDir)) {
        fileModel.navigateTo(QDir::homePath());
    }

    QQmlApplicationEngine engine;
    engine.addImageProvider(QStringLiteral("fileicon"), new FileIconProvider());
    engine.rootContext()->setContextProperty(QStringLiteral("FileModel"), &fileModel);

    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed,
                     &app, []() { QCoreApplication::exit(-1); },
                     Qt::QueuedConnection);

    engine.loadFromModule(QStringLiteral("Qwarks.Files"), QStringLiteral("Main"));
    return app.exec();
}
