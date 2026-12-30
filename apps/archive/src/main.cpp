#include "ArchiveBackend.h"

#include <QCommandLineParser>
#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    app.setOrganizationName(QStringLiteral("Qwarks"));
    app.setApplicationName(QStringLiteral("Qwarks Archive Manager"));
    app.setApplicationVersion(QStringLiteral("0.1.0"));
    app.setDesktopFileName(QStringLiteral("qwarks-archive"));

    QQuickStyle::setStyle(QStringLiteral("Basic"));

    QCommandLineParser parser;
    parser.setApplicationDescription(QStringLiteral("Qwarks Archive Manager"));
    parser.addHelpOption();
    parser.addVersionOption();
    parser.addPositionalArgument(QStringLiteral("archive"), QStringLiteral("Archive file to open"));
    parser.process(app);

    ArchiveBackend backend;
    const QStringList args = parser.positionalArguments();
    if (!args.isEmpty()) {
        backend.openArchive(args.first());
    }

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("archiveBackend"), &backend);
    engine.load(QUrl(QStringLiteral("qrc:/qt/qml/QwarksArchive/qml/Main.qml")));
    if (engine.rootObjects().isEmpty()) {
        return -1;
    }

    return app.exec();
}
