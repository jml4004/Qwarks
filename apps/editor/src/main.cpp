#include <QCommandLineParser>
#include <QFileInfo>
#include <QGuiApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>

#include "EditorBackend.h"

int main(int argc, char *argv[])
{
    QQuickStyle::setStyle(QStringLiteral("Basic"));

    QGuiApplication app(argc, argv);
    app.setApplicationName(QStringLiteral("qwarks-editor"));
    app.setApplicationDisplayName(QStringLiteral("Qwarks Editor"));
    app.setApplicationVersion(QStringLiteral("0.1.0"));
    app.setOrganizationName(QStringLiteral("Qwarks"));

    if (QIcon::themeName().isEmpty()) {
        QIcon::setThemeName(QStringLiteral("Papirus"));
    }

    QCommandLineParser parser;
    parser.setApplicationDescription(QStringLiteral("Qwarks native Qt 6 / QML Text & Code Editor"));
    parser.addHelpOption();
    parser.addVersionOption();
    parser.addPositionalArgument(QStringLiteral("files"),
                                 QStringLiteral("Optional files to open in tabs"),
                                 QStringLiteral("[files...]"));
    parser.process(app);

    QStringList initialFiles;
    for (const QString &arg : parser.positionalArguments()) {
        QFileInfo fi(arg);
        initialFiles.append(fi.absoluteFilePath());
    }

    EditorBackend backend(initialFiles);

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("EditorBackend"), &backend);

    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed,
                     &app, []() { QCoreApplication::exit(-1); },
                     Qt::QueuedConnection);

    engine.loadFromModule(QStringLiteral("Qwarks.Editor"), QStringLiteral("Main"));
    return app.exec();
}
